using System.Text;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.MusicXml;

/// <summary>Ties from one voice of a staff to another.</summary>
public class TiedVoicesTests
{
    private const string TieStart = "<tie type=\"start\"/>", TieStop = "<tie type=\"stop\"/>", Back = "<backup><duration>4</duration></backup>";

    [Fact]
    public void A_tie_stop_is_never_joined_to_a_tie_of_another_voice_that_starts_after_it() =>
        // The first voice's second minim is tied on; the second voice's first note only ends a tie started nowhere.
        Assert.Equal(["0:E/960", "0:C/480", "960:C/2880"], Read(
            Note("E", 2, "", 1) + Note("C", 2, TieStart, 1) + Back + Note("C", 1, TieStop, 2),
            Note("C", 4, TieStop, 1)));

    [Fact]
    public void An_arpeggio_is_held_into_the_chord_of_its_own_measure_though_the_chords_voice_is_written_first()
    {
        string measure = Note("G", 2, "", 1) + Note("C", 2, TieStop, 1) + Back + Note("C", 1, TieStart, 2) + Note("E", 1, "", 2);

        Assert.Equal(["0:G/960", "0:C/1920", "480:E/480", "1920:G/960", "1920:C/1920", "2400:E/480"], Read(measure, measure));
    }

    [Fact]
    public void A_tie_stop_takes_no_tie_of_another_voice_that_still_sounds()
    {
        // C held through three measures; in the second the other voice strikes it too, with the end of a tie started nowhere.
        Assert.Equal(["0:C/5760", "1920:C/480"], Read(
            Note("C", 4, TieStart, 1),
            Note("C", 4, TieStop + TieStart, 1) + Back + Note("C", 1, TieStop, 2),
            Note("C", 4, TieStop, 1)));
    }

    [Fact]
    public void Unisons_tied_in_two_voices_keep_each_its_own_tie() =>
        // Both are tied over the bar line: the first voice's C from beat 4 into a whole note, the second's, a whole note, into a crotchet.
        Assert.Equal(["0:E/1440", "0:C/2400", "1440:C/2400"], Read(
            Note("E", 3, "", 1) + Note("C", 1, TieStart, 1) + Back + Note("C", 4, TieStart, 2),
            Note("C", 4, TieStop, 1) + Back + Note("C", 1, TieStop, 2)));

    private static List<string> Read(params string[] measures)
    {
        string xml = "<score-partwise><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">"
            + string.Concat(measures.Select((notes, index) => $"<measure number=\"{index + 1}\">"
                + (index == 0 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>" : "") + notes + "</measure>"))
            + "</part></score-partwise>";
        return [.. MusicXmlImporter.Import(Encoding.UTF8.GetBytes(xml)).Notes.OrderBy(note => note.Span.Onset.Value).ThenByDescending(note => note.Pitch.MidiNumber)
            .Select(note => $"{note.Span.Onset.Value}:{"C D EF G A B"[note.Pitch.MidiNumber % 12]}/{note.Span.Duration}")];
    }

    private static string Note(string step, int duration, string tie, int voice) =>
        $"<note><pitch><step>{step}</step><octave>5</octave></pitch><duration>{duration}</duration>{tie}<voice>{voice}</voice></note>";
}