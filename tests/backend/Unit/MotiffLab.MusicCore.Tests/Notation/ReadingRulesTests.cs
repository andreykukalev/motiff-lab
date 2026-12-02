using System.Text.Json;
using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Tests.Import.Transcription;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>
/// v1.8 з-3а: a recording's own notes written for reading: the pedal holds a note to the next onset on its staff, and
/// a common syncopation takes one value. Only how the notes are written; other scores, variations of heard notes
/// among them, are written as before. Synthetic notes.
/// </summary>
public class ReadingRulesTests
{
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";
    private static readonly XNamespace s_xml = XNamespace.Xml;

    private const long Bar = 1920;

    private static Note Note(string id, int pitch, long onset, long duration) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = 0,
        Attribution = Attribution.Detected(0.9),
    };

    private static (GeneratedNotation Notation, XDocument Mei) Write(Note[] notes, bool asHeard, TickSpan[]? pedal = null, bool? recording = null)
    {
        GeneratedNotation notation = NotationGenerator.Generate(notes, MeterMap.Default, [], new Tick(Bar), asHeard: asHeard, pedal: pedal, recording: recording ?? asHeard);
        return (notation, XDocument.Parse(notation.Mei));
    }

    private static XElement ById(XDocument mei, string id) =>
        Assert.Single(mei.Descendants(), element => (string?)element.Attribute(s_xml + "id") == id);

    private static string[] Rests(XDocument mei) => [.. mei.Descendants(s_mei + "rest").Select(rest => (string)rest.Attribute("dur")!)];

    [Fact]
    public void For_reading_the_pedal_holds_a_note_to_the_next_on_its_staff_while_it_is_down()
    {
        // C5 let go after an 8th; D5 on beat 3.
        Note[] notes = [Note("a", 72, 0, 230), Note("b", 74, 960, 960)];

        (GeneratedNotation free, XDocument freeMei) = Write(notes, asHeard: true);
        (GeneratedNotation held, XDocument heldMei) = Write(notes, asHeard: true, pedal: [TickSpan.FromBounds(Tick.Zero, new Tick(1000))]);
        (_, XDocument liftedMei) = Write(notes, asHeard: true, pedal: [TickSpan.FromBounds(Tick.Zero, new Tick(480))]);

        Assert.Equal("8", (string)ById(freeMei, "a").Attribute("dur")!);
        Assert.Equal(["8", "4"], Rests(freeMei));
        Assert.Equal("2", (string)ById(heldMei, "a").Attribute("dur")!);
        Assert.Empty(Rests(heldMei));
        Assert.Equal((0, 1), (free.LengthenedNoteCount, held.LengthenedNoteCount));

        // Lifted on beat 2, the note sounds a quarter and the rest stays.
        Assert.Equal("4", (string)ById(liftedMei, "a").Attribute("dur")!);
        Assert.Equal(["4"], Rests(liftedMei));

        // Written for reading, the pedal is not marked; «Как сыграно» keeps the lengths as played.
        Assert.Empty(heldMei.Descendants(s_mei + "pedal"));
        Assert.Equal("8", (string)ById(Write(notes, asHeard: false, pedal: [TickSpan.FromBounds(Tick.Zero, new Tick(1000))]).Mei, "a").Attribute("dur")!);
    }

    [Fact]
    public void For_reading_a_common_syncopation_is_one_value_and_other_scores_keep_the_tie()
    {
        // 8th, quarter, 8th, half: the quarter starts half a beat in and crosses beat 2.
        Note[] notes = [Note("a", 72, 0, 240), Note("b", 74, 240, 480), Note("c", 76, 720, 240), Note("d", 77, 960, 960)];

        (_, XDocument reading) = Write(notes, asHeard: true);
        (_, XDocument imported) = Write(notes, asHeard: false);

        XElement syncopated = ById(reading, "b");
        Assert.Equal(("4", null), ((string)syncopated.Attribute("dur")!, (string?)syncopated.Attribute("tie")));
        XElement tied = ById(imported, "b");
        Assert.Equal(("8", "i"), ((string)tied.Attribute("dur")!, (string?)tied.Attribute("tie")));
    }

    [Fact]
    public void For_reading_a_rest_is_never_syncopated()
    {
        // A rest from half a beat to half a beat later stays two 8th rests, the beat shown.
        Note[] notes = [Note("a", 72, 0, 240), Note("b", 74, 720, 1200)];

        (_, XDocument reading) = Write(notes, asHeard: true);

        Assert.Equal(["8", "8"], Rests(reading));
    }

    [Fact]
    public void For_reading_the_last_chord_on_a_staff_is_held_while_the_pedal_is_down()
    {
        // C5 let go after an 8th, nothing after it; the pedal comes up on beat 3, or after the last bar.
        Note[] notes = [Note("a", 72, 0, 230)];

        Assert.Equal("8", (string)ById(Write(notes, asHeard: true).Mei, "a").Attribute("dur")!);
        Assert.Equal("2", (string)ById(Write(notes, asHeard: true, pedal: [TickSpan.FromBounds(Tick.Zero, new Tick(960))]).Mei, "a").Attribute("dur")!);
        XElement held = ById(Write(notes, asHeard: true, pedal: [TickSpan.FromBounds(Tick.Zero, new Tick(5 * Bar))]).Mei, "a");
        Assert.Equal(("1", null), ((string)held.Attribute("dur")!, (string?)held.Attribute("tie")));
    }

    [Fact]
    public void A_variation_of_heard_notes_is_written_as_before()
    {
        // Lead's decision (з-3а review): a variation keeps neither rule, whatever the pedal.
        Note[] notes = [Note("a", 72, 0, 230), Note("b", 74, 240, 480), Note("c", 76, 720, 240), Note("d", 77, 1440, 480)];
        TickSpan[] pedal = [TickSpan.FromBounds(Tick.Zero, new Tick(Bar))];

        string before = NotationGenerator.Generate(notes, MeterMap.Default, [], new Tick(Bar), asHeard: true).Mei;
        (GeneratedNotation variation, XDocument mei) = Write(notes, asHeard: true, pedal, recording: false);

        Assert.Equal(before, variation.Mei);
        Assert.Equal(("8", "i"), ((string)ById(mei, "b").Attribute("dur")!, (string?)ById(mei, "b").Attribute("tie")));
        Assert.Equal(("8", null), ((string)ById(mei, "c").Attribute("dur")!, (string?)ById(mei, "c").Attribute("tie")));
    }

    [Fact]
    public void Another_version_above_takes_both_rules_from_its_own_pedal()
    {
        Note[] notes = [Note("a", 72, 0, 230), Note("b", 74, 240, 480), Note("c", 76, 720, 240), Note("d", 77, 1440, 480)];
        NotationOssia version = new("Recital", notes, AsHeard: true, Pedal: [TickSpan.FromBounds(new Tick(720), new Tick(1500))], Recording: true);

        XDocument mei = XDocument.Parse(NotationGenerator.Generate(notes, MeterMap.Default, [], new Tick(Bar), ossias: [version]).Mei);

        // The quarter across beat 2 is one value; under the pedal the 8th on beat 2½ is held on, tied over the middle.
        Assert.Equal(("4", null), ((string)ById(mei, "ossia-b").Attribute("dur")!, (string?)ById(mei, "ossia-b").Attribute("tie")));
        Assert.Equal("i", (string?)ById(mei, "ossia-c").Attribute("tie"));
        Assert.Equal(("8", "i"), ((string)ById(mei, "b").Attribute("dur")!, (string?)ById(mei, "b").Attribute("tie")));
    }

    [Fact]
    public void Through_the_facade_the_piece_heard_takes_the_rules_and_a_variation_of_it_does_not()
    {
        // Eight bars at a quarter of 0.5 s: the bass on every beat, above it 8th–quarter–8th–half, the quarter across beat 2.
        (int Step, int Length, int Pitch)[] bars = [.. Enumerable.Range(0, 8).SelectMany(bar => new (int, int, int)[]
        {
            (bar * 16, 4, 36), ((bar * 16) + 4, 4, 48), ((bar * 16) + 8, 4, 48), ((bar * 16) + 12, 4, 48),
            (bar * 16, 2, 72), ((bar * 16) + 2, 4, 74), ((bar * 16) + 6, 2, 76), ((bar * 16) + 8, 8, 77),
        })];
        byte[] midi = LivePlaying.Heard(LivePlaying.At(1_000_000, 125_000, bars));
        var facade = new MusicCoreFacade();
        string open = $$$"""{"id": "p_sync", "now": "2026-12-02T12:00:00Z", "transcription": {"engine": "transkun", "milliseconds": 60000, "parts": [{"index": 0, "midi": "{{{Convert.ToBase64String(midi)}}}"}]}}""";
        Assert.Equal(1, Json(facade.Open("Recital.m4a", [], open)).GetProperty("piece").GetInt32());
        Call(facade, "select", """{"bars": {"first": 2, "last": 2}}""");
        Call(facade, "try", """{"chip": "v1.halfTime"}""");

        int Tied(string of) => XDocument.Parse(Call(facade, "notation", $$"""{"of": "{{of}}"}""").GetProperty("mei").GetString()!)
            .Descendants(s_mei + "note").Count(note => (string?)note.Attribute("tie") == "i");
        (int piece, int variation) = (Tied("piece"), Tied("variation"));

        // The piece writes each syncopated quarter as one value; the variation, the same notes outside bar 2, ties them.
        Assert.True(piece + 6 <= variation, $"tied notes: piece {piece}, variation {variation}");
    }

    [Fact]
    public void Another_versions_pedal_comes_out_in_the_scores_ticks_through_its_anchors()
    {
        // 480 a quarter at 120 a minute: a press over 0–0.2 s, a note, a press over 0.75–1 s. The anchors play the
        // score's tick 480 at 0.5 s and 4320 at 1.5 s, so the first press falls wholly before the score starts.
        (long At, byte[] Event)[] events =
        [
            (0, [0xB0, 64, 127]), (192, [0xB0, 64, 0]), (240, [0x90, 60, 64]), (720, [0xB0, 64, 127]), (960, [0xB0, 64, 0]), (1000, [0x80, 60, 0]),
        ];
        var track = new List<byte>();
        long last = 0;
        foreach ((long at, byte[] message) in events)
        {
            track.AddRange(Vlq(at - last));
            track.AddRange(message);
            last = at;
        }

        track.AddRange([0, 0xFF, 0x2F, 0]);
        byte[] midi = [.. "MThd"u8, 0, 0, 0, 6, 0, 0, 0, 1, 0x01, 0xE0, .. "MTrk"u8, 0, 0, (byte)(track.Count >> 8), (byte)track.Count, .. track];
        var version = new SavedPerformance("perf_1", "Live", PerformanceSource.Recording, midi, 0, [new Anchor(new Tick(480), 500_000), new Anchor(new Tick(4320), 1_500_000)]);

        Assert.Equal([TickSpan.FromBounds(new Tick(1440), new Tick(2400))], PerformancesSession.Pedal(version));
    }

    /// <summary>A MIDI variable-length quantity.</summary>
    private static byte[] Vlq(long value)
    {
        var bytes = new List<byte> { (byte)(value & 0x7F) };
        while ((value >>= 7) > 0)
        {
            bytes.Insert(0, (byte)((value & 0x7F) | 0x80));
        }

        return [.. bytes];
    }
}