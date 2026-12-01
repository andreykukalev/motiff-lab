using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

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
}