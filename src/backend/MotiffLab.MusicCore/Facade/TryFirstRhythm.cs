using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// tryFirst.rhythm (v1.18 «Сначала сам», the lead's decision 14): the hint «Ритм», the selection's rhythm on a line for each
/// hand (<see cref="RhythmLine"/>) as MEI for the iPad to engrave as the Reference's music, with the doubt of the notes it
/// rests on. Its own class keeps the rhythm's types out of <see cref="OpenPiece"/>'s coupling.
/// </summary>
internal static class TryFirstRhythm
{
    /// <summary>{"mei", "doubt"?}: the rhythm of <paramref name="hand"/>'s notes in the selection, or of both hands when null.</summary>
    public static string Answer(SessionPiece state, MotifSelection selection, Hand? hand)
    {
        Note[] chosen = MotifAnalyzer.Chosen(state.Notes, selection);
        GeneratedNotation line = RhythmLine.Of(chosen, state.Piece.Meter, selection.Span, hand, Transcribed.IsHeard(state.Piece));
        NoteDoubt doubt = state.Doubt();
        string? said = doubt.Sentence(doubt.BarsOf(selection.NoteIds));
        return Facade.Answer.Write(json =>
        {
            json.WriteString("mei", line.Mei);
            if (said is not null)
            {
                json.WriteString("doubt", said);
            }
        });
    }
}
