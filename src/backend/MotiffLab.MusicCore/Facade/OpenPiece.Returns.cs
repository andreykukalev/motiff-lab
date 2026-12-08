using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// understand's "returns" (v1.17 plan item 1, «Где ещё звучит эта гармония»): the piece's harmony lane read in the key shown
/// and handed to <see cref="HarmonyReturns"/>. How the move is matched and said belongs there, not here.
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// The piece's key and harmony lanes in the key shown (<paramref name="view"/>, as the signs), the chords on recognised notes
    /// still to check unclear (as the map's, <see cref="NoteDoubt.On(PieceDna)"/>): what the returns and «Сам»'s key and chords read.
    /// </summary>
    private PieceDna HarmonyInKey(KeyView view)
    {
        SessionPiece state = State;
        return state.Doubt().On(PieceDna.HarmonyOf(view.Notes, Piece.Meter, view.Keys, Piece.End, state.Structure.Sections));
    }

    /// <summary>
    /// Where else the selection's harmony is heard (<see cref="HarmonyReturns"/>), its chords named in the key shown
    /// (<see cref="HarmonyInKey"/>); null for fewer than two chords.
    /// </summary>
    private MotifFact? HarmonyReturned(PieceDna map, KeyView view, MotifSelection selection) =>
        HarmonyReturns.Fact(map, view.Notes, selection.FirstBar, selection.LastBar, Words);
}