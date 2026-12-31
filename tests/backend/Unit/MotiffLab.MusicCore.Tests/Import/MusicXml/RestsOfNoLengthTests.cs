using System.Text;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.MusicXml;

/// <summary>A score with rests that last nothing, as some notation apps hide them in an uneven tuplet, opens as if they were not there.</summary>
public class RestsOfNoLengthTests
{
    private const string Hidden = "<note print-object=\"no\"><rest/><duration>0</duration><voice>1</voice><time-modification><actual-notes>14</actual-notes><normal-notes>16</normal-notes></time-modification></note>";

    private const string Score = $"""
        <score-partwise><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">
        <measure number="1"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>
        {Hidden}<note><pitch><step>C</step><octave>4</octave></pitch><duration>3</duration></note>{Hidden}<forward><duration>0</duration><voice>1</voice></forward><note><rest/><duration>1</duration></note></measure>
        <measure number="2"><note><rest measure="yes"/><duration>0</duration></note></measure>
        <measure number="3"><note><pitch><step>D</step><octave>4</octave></pitch><duration>4</duration></note>{Hidden}</measure>
        </part></score-partwise>
        """;

    [Fact]
    public void The_score_opens_with_its_notes_in_their_places_and_only_the_rest_that_lasts()
    {
        ImportedPiece piece = PieceImporter.Import("hidden.musicxml", Encoding.UTF8.GetBytes(Score)).Piece!;

        Assert.Equal([(60, new TickSpan(Tick.Zero, 1440)), (62, new TickSpan(new Tick(3840), 1920))], piece.Notes.Select(static note => (note.Pitch.MidiNumber, note.Span)));
        Assert.Equal(new TickSpan(new Tick(1440), 480), Assert.Single(piece.MusicXml!.Rests).Span);
        Assert.Empty(piece.MusicXml.Spaces);
    }
}