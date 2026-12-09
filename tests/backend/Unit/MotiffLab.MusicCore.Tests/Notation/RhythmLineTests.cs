using System.Text.Json.Nodes;
using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>
/// The hint «Ритм» of «Сам» (v1.18, the lead's decision 14, <see cref="RhythmLine"/>): a selection's rhythm without pitch on
/// a one-line staff per hand, by the notation's rules: the selection's bars, rests, dots, ties across beats and bars, a
/// pickup, a start mid-bar, triplets; notes struck together one stroke.
/// </summary>
public class RhythmLineTests
{
    private const long Quarter = 480;
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";
    private static readonly MeterMap s_four = new([new MeterChange(Tick.Zero, new TimeSignature(4, 4))]);

    private static Note Note(string id, long onset, long length, int pitch = 60, Hand? hand = null) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), length),
        Velocity = 80,
        Track = 0,
        Hand = hand is { } value ? new Attributed<Hand>(value, Attribution.Imported) : null,
        Attribution = Attribution.Imported,
    };

    /// <summary>Each staff's bars as tokens: a note's value with its dots and "~" where it ties on, "r" before a rest, "R" a whole bar's rest, "3[ … ]" a triplet.</summary>
    private static string[] Lines(string mei)
    {
        XDocument document = XDocument.Parse(mei);
        int[] staves = [.. document.Descendants(s_mei + "staffDef").Select(static staff => (int)staff.Attribute("n")!)];
        return [.. staves.Select(staff => string.Join(" | ", document.Descendants(s_mei + "measure").Select(measure =>
            $"{(string)measure.Attribute("n")!}: {string.Join(" ", measure.Elements(s_mei + "staff").Single(element => (int)element.Attribute("n")! == staff).Descendants().Select(Token).Where(static token => token.Length > 0))}")))];
    }

    private static string Token(XElement element)
    {
        string Value() => (string)element.Attribute("dur")! + new string('.', (int?)element.Attribute("dots") ?? 0);
        return element.Name.LocalName switch
        {
            "note" => Value() + ((string?)element.Attribute("tie") is "i" or "m" ? "~" : ""),
            "rest" => "r" + Value(),
            "mRest" => "R",
            "tuplet" => (string)element.Attribute("num")! + "[",
            _ => "",
        };
    }

    private static string Rhythm(IReadOnlyList<Note> notes, TickSpan span, Hand? hand = null, MeterMap? meter = null) =>
        RhythmLine.Of(notes, meter ?? s_four, span, hand, heard: false).Mei;

    [Fact]
    public void Each_value_is_written_with_its_rests_and_dots_and_a_chord_is_one_stroke_with_no_pitch()
    {
        Note[] notes =
        [
            Note("a", 0, 720, 60), Note("b", 0, 720, 64), Note("c", 0, 720, 67), // a chord: one stroke
            Note("d", 720, 240), Note("e", 3 * Quarter, Quarter, 72),
            Note("f", 4 * Quarter, 2 * Quarter, 55), Note("g", 6 * Quarter, 2 * Quarter),
            Note("h", 8 * Quarter, 4 * Quarter),
        ];
        string mei = Rhythm(notes, new TickSpan(Tick.Zero, 12 * Quarter));

        Assert.Equal(["1: 4. 8 r4 4 | 2: 2 2 | 3: 1"], Lines(mei));
        XDocument document = XDocument.Parse(mei);
        Assert.Empty(document.Descendants(s_mei + "chord"));
        Assert.All(document.Descendants(s_mei + "note"), static note => Assert.Equal(("e", "4", null), ((string?)note.Attribute("pname"), (string?)note.Attribute("oct"), (string?)note.Attribute("accid"))));
        XElement staff = document.Descendants(s_mei + "staffDef").Single();
        Assert.Equal(("1", "perc"), ((string?)staff.Attribute("lines"), (string?)staff.Attribute("clef.shape")));
        Assert.Equal("0", (string?)document.Descendants(s_mei + "scoreDef").First().Attribute("keysig"));
    }

    [Fact]
    public void A_note_is_tied_across_the_beat_and_the_bar_line_as_the_notation_writes_it()
    {
        // A half on the second beat crosses the middle of 4/4: two quarters tied, as the score writes it; then over the bar line.
        Note[] notes = [Note("a", 0, Quarter), Note("b", Quarter, 2 * Quarter), Note("c", 3 * Quarter, 2 * Quarter), Note("d", 5 * Quarter, Quarter)];
        Assert.Equal(["1: 4 4~ 4 4~ | 2: 4 4 r2"], Lines(Rhythm(notes, new TickSpan(Tick.Zero, 8 * Quarter))));
    }

    [Fact]
    public void A_held_note_ends_at_the_hands_next_onset()
    {
        // A bass held under three quarters in the same hand: the hand strikes four quarters.
        Note[] notes = [Note("a", 0, 4 * Quarter, 48), Note("b", Quarter, Quarter, 64), Note("c", 2 * Quarter, Quarter, 64), Note("d", 3 * Quarter, Quarter, 64)];
        Assert.Equal(["1: 4 4 4 4"], Lines(Rhythm(notes, new TickSpan(Tick.Zero, 4 * Quarter))));
    }

    [Fact]
    public void A_pickup_and_a_start_mid_bar_keep_their_bars_with_rests_before()
    {
        var waltz = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(3, 4))], Quarter);
        Note[] pickup = [Note("a", 0, Quarter), Note("b", Quarter, 3 * Quarter)];
        string mei = Rhythm(pickup, new TickSpan(Tick.Zero, 4 * Quarter), meter: waltz);
        Assert.Equal(["0: 4 | 1: 2."], Lines(mei));
        Assert.Equal("false", (string?)XDocument.Parse(mei).Descendants(s_mei + "measure").First().Attribute("metcon"));

        // The selection starts on the third beat of bar 2: its notes only, after rests.
        Note[] late = [Note("c", 6 * Quarter, Quarter), Note("d", 7 * Quarter, Quarter), Note("e", 8 * Quarter, 4 * Quarter)];
        Assert.Equal(["2: r2 4 4 | 3: 1"], Lines(Rhythm(late, new TickSpan(new Tick(6 * Quarter), 6 * Quarter))));
    }

    [Fact]
    public void Triplets_are_written_as_triplets()
    {
        Note[] notes = [Note("a", 0, 160), Note("b", 160, 160), Note("c", 320, 160), Note("d", Quarter, 3 * Quarter)];
        Assert.Equal(["1: 3[ 8 8 8 4~ 2"], Lines(Rhythm(notes, new TickSpan(Tick.Zero, 4 * Quarter))));
    }

    [Fact]
    public void Each_hand_has_its_own_line_unless_one_hand_is_asked_or_the_hands_are_not_known()
    {
        Note[] notes = [Note("r1", 0, 2 * Quarter, 72, Hand.Right), Note("r2", 2 * Quarter, 2 * Quarter, 74, Hand.Right), Note("l1", 0, 4 * Quarter, 48, Hand.Left)];
        var span = new TickSpan(Tick.Zero, 4 * Quarter);

        Assert.Equal(["1: 2 2", "1: 1"], Lines(Rhythm(notes, span)));
        Assert.Equal(["1: 2 2"], Lines(Rhythm(notes, span, Hand.Right)));
        Assert.Equal(["1: 1"], Lines(Rhythm(notes, span, Hand.Left)));
        // No hands: every note on one line.
        Note[] unknown = [.. notes.Select(static note => note with { Hand = null })];
        Assert.Equal(["1: 2 2"], Lines(Rhythm(unknown, span)));
    }

    [Fact]
    public void A_chord_spread_in_a_recording_is_one_stroke_as_the_score_joins_it()
    {
        // Three notes within a 32nd, each still sounding: one spread chord heard, written as one stroke.
        Note[] spread = [Note("a", 0, Quarter, 48), Note("b", 25, Quarter - 25, 55), Note("c", 50, Quarter - 50, 64), Note("d", 2 * Quarter, 2 * Quarter)];
        var span = new TickSpan(Tick.Zero, 4 * Quarter);
        Assert.Equal(["1: 4 r4 2"], Lines(RhythmLine.Of(spread, s_four, span, null, heard: true).Mei));
        Assert.NotEqual(["1: 4 r4 2"], Lines(Rhythm(spread, span)));
    }

    [Fact]
    public void The_facade_answers_the_selections_rhythm_for_both_hands_or_one()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru"}"""))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", """{"bars":{"first":1,"last":2}}""");

        JsonNode both = JsonNode.Parse(facade.Call(piece, "tryFirst.rhythm", null))!;
        Assert.Equal(2, Lines(both["mei"]!.GetValue<string>()).Length);
        Assert.Null(both["doubt"]);
        JsonNode right = JsonNode.Parse(facade.Call(piece, "tryFirst.rhythm", """{"hand":"right"}"""))!;
        Assert.Single(Lines(right["mei"]!.GetValue<string>()));
    }
}