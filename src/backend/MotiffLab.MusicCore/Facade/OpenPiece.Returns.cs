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
    /// Where else the selection's harmony is heard (<see cref="HarmonyReturns"/>), its chords named in the key shown
    /// (<paramref name="view"/>, as the signs), the chords on recognised notes still to check unclear (as the map's,
    /// <see cref="NoteDoubt.On(PieceDna)"/>); null for fewer than two chords.
    /// </summary>
    private MotifFact? HarmonyReturned(KeyView view, MotifSelection selection)
    {
        SessionPiece state = State;
        PieceDna map = state.Doubt().On(PieceDna.HarmonyOf(view.Notes, Piece.Meter, view.Keys, Piece.End, state.Structure.Sections));
        return HarmonyReturns.Fact(map, view.Notes, selection.FirstBar, selection.LastBar, Words);
    }
}