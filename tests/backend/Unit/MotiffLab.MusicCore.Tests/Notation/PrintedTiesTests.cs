using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Notation.PrintedScores;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>«Как напечатано» where voices share their notes: ties of a chord's own notes, notes held into another voice, a tuplet two voices write together.</summary>
public class PrintedTiesTests
{
    [Fact]
    public void A_chord_with_one_note_tied_is_one_chord_with_that_note_s_tie_alone()
    {
        // C, E and G, of which the E is held on under a new C and G, and into the next bar with them struck again.
        MusicXmlImport score = Score(1, "4/4",
            N("C4", 24, "half") + N("E4", 24, "half", more: Tie("start"), chord: true) + N("G4", 24, "half", chord: true)
                + N("C4", 24, "half") + N("E4", 24, "half", more: Tie("stop") + Tie("start"), chord: true) + N("G4", 24, "half", chord: true),
            N("D4", 48, "whole") + N("E4", 48, "whole", more: Tie("stop"), chord: true));

        XDocument mei = Printed(score);

        XElement[] chords = [.. mei.Descendants(s_mei + "chord")];
        Assert.Equal(["2", "2", "1"], chords.Select(static chord => (string?)chord.Attribute("dur")));
        Assert.Equal([null, "i", null, null, "m", null, null, "t"], chords.SelectMany(static chord => chord.Elements(s_mei + "note")).Select(static note => (string?)note.Attribute("tie")));
        // Each note struck has its own id, by which the app finds it; only the held one's later pieces are numbered.
        string held = Ids(chords[0])[1];
        Assert.Equal([held, held + "-2", held + "-3"], chords.Select(chord => Ids(chord).Single(id => id.StartsWith(held, StringComparison.Ordinal))));
        Assert.Equal(6, chords.SelectMany(Ids).Count(static id => !id.Contains('-', StringComparison.Ordinal)));
    }

    [Fact]
    public void A_note_held_into_another_voice_stays_in_both_and_its_tie_names_both_notes()
    {
        // G is struck in the lower voice and held on in the upper one, then over the bar line back in the lower one.
        MusicXmlImport score = Score(1, "2/4",
            Forward(12, "1") + N("G4", 12, "quarter", more: Tie("stop") + Tie("start")) + Back(24)
                + N("G4", 12, "quarter", voice: "2", more: Tie("start")) + N("C4", 12, "quarter", voice: "2"),
            N("C5", 24, "half") + Back(24) + N("G4", 24, "half", voice: "2", more: Tie("stop")));

        XDocument mei = Printed(score);

        Assert.Equal(0, NotationGenerator.FromMusicXml(score).AppWrittenBarCount);
        XElement[] held = [.. mei.Descendants(s_mei + "note").Where(static note => (string?)note.Attribute("pname") == "g")];
        string struck = (string)held.Single(static note => (string?)note.Parent!.Attribute("n") == "2" && (string?)note.Attribute("dur") == "4").Attribute(s_xml + "id")!;
        Assert.DoesNotContain('-', struck);
        Assert.Equal([("#" + struck, "#" + struck + "-2"), ("#" + struck + "-2", "#" + struck + "-3")],
            mei.Descendants(s_mei + "tie").Select(static tie => ((string)tie.Attribute("startid")!, (string)tie.Attribute("endid")!)).Order());
        // The page's engine joins such notes by the elements alone.
        Assert.All(held, static note => Assert.Null(note.Attribute("tie")));
    }

    [Fact]
    public void A_triplet_whose_first_note_is_in_another_voice_begins_with_a_space()
    {
        // The upper voice skips a quarter and the triplet's first eighth, which the lower voice holds.
        MusicXmlImport score = Score(1, "3/4",
            N("A4", 12, "quarter") + Forward(16, "1") + N("B4", 4, "eighth", more: Triplet + Beam("begin")) + N("A4", 4, "eighth", more: Triplet + Beam("end"))
                + Back(36) + Forward(12, "2") + N("C5", 12, "quarter", voice: "2") + N("D5", 4, "eighth", voice: "2", more: Triplet) + Forward(8, "2"));

        XDocument mei = Printed(score);

        Assert.Equal(0, NotationGenerator.FromMusicXml(score).AppWrittenBarCount);
        XElement[] tuplets = [.. mei.Descendants(s_mei + "tuplet")];
        Assert.Equal(["space 8, note 8, note 8", "note 8, space 4"], tuplets.Select(static tuplet =>
            string.Join(", ", tuplet.Descendants().Where(static element => element.Attribute("dur") is not null).Select(static element => $"{element.Name.LocalName} {(string?)element.Attribute("dur")}"))));
        Assert.All(tuplets, static tuplet => Assert.Equal("3", (string?)tuplet.Attribute("num")));
    }

    [Fact]
    public void A_corrected_voice_a_note_is_held_into_leaves_the_bar_to_the_rules_with_every_id_once()
    {
        MusicXmlImport score = Score(1, "3/4",
            Forward(12, "1") + N("G4", 12, "quarter", more: Tie("stop")) + N("A4", 12, "quarter") + Back(36)
                + N("G4", 12, "quarter", voice: "2", more: Tie("start")) + N("C4", 24, "half", voice: "2"));
        Note[] notes = [.. score.Notes.Select(static note => note.Pitch.MidiNumber == 69 ? note with { Span = new TickSpan(note.Span.Onset, 240) } : note)];

        GeneratedNotation notation = NotationGenerator.Generate(notes, score.Meter, [], score.End, printed: PrintedNotation.Of(score));

        Assert.Equal(1, notation.AppWrittenBarCount);
        string[] ids = Ids(XDocument.Parse(notation.Mei).Root!);
        Assert.Equal(ids.Distinct(), ids);
        Assert.All(score.Notes, note => Assert.Contains(note.Id, ids));
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_note_held_on_in_two_voices_at_once_leaves_the_bar_to_the_rules_with_every_id_once(bool overTheBarLine)
    {
        // One head of two voices, each of which holds the G struck before it.
        string both = N("G4", 12, "quarter", more: Tie("stop") + Tie("start")) + N("G4", 12, "quarter", more: Tie("stop"));
        string struck = N("G4", 12, "quarter", voice: "2", more: Tie("start")), held = N("G4", 12, "quarter", voice: "2", more: Tie("stop")) + N("C4", 12, "quarter", voice: "2");
        MusicXmlImport score = overTheBarLine
            ? Score(1, "2/4", N("C5", 24, "half") + Back(24) + N("C4", 12, "quarter", voice: "2") + struck, both + Back(24) + held)
            : Score(1, "3/4", struck + held + Back(24) + both);

        GeneratedNotation notation = NotationGenerator.FromMusicXml(score);

        Assert.Equal(1, notation.AppWrittenBarCount);
        XDocument mei = XDocument.Parse(notation.Mei);
        string[] ids = Ids(mei.Root!);
        Assert.Equal(ids.Distinct(), ids);
        Assert.All(mei.Descendants(s_mei + "tie").SelectMany(static tie => new[] { (string)tie.Attribute("startid")!, (string)tie.Attribute("endid")! }), end => Assert.Contains(end[1..], ids));
    }

    [Fact]
    public void A_note_added_beside_a_held_one_keeps_the_bar_as_printed()
    {
        // The upper voice has room at the bar's end, but writes a note the lower one holds.
        MusicXmlImport score = Score(1, "3/4",
            Forward(12, "1") + N("G4", 12, "quarter", more: Tie("stop")) + Forward(12, "1") + Back(36) + N("G4", 12, "quarter", voice: "2", more: Tie("start")) + N("C4", 24, "half", voice: "2"));
        Note added = score.Notes[0] with { Id = "added", Pitch = new Pitch(79), Span = new TickSpan(new Tick(960), 480), Source = null, Attribution = Attribution.UserEdited };

        GeneratedNotation notation = NotationGenerator.Generate([.. score.Notes, added], score.Meter, [], score.End, printed: PrintedNotation.Of(score));

        Assert.Equal(0, notation.AppWrittenBarCount);
        Assert.Contains("added", Ids(XDocument.Parse(notation.Mei).Root!));
    }

    [Fact]
    public void A_tie_between_voices_is_one_of_the_signs_drawn()
    {
        MusicXmlImport score = Score(1, "2/4",
            N("C5", 24, "half") + Back(24) + N("G4", 24, "half", voice: "2", more: Tie("start")),
            N("G4", 24, "half", more: Tie("stop")) + Back(24) + N("C4", 24, "half", voice: "2"));

        Assert.Equal(["timeSignature", "treble", "tie"], DrawnSigns.Of(NotationGenerator.FromMusicXml(score).Mei, 1, 2, atStart: true, Words.English).Select(static sign => sign.Kind));
    }
}