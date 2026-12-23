using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// understand's answers over the piece's harmony in the key shown: "returns" (v1.17 plan item 1, «Где ещё звучит эта
/// гармония», <see cref="HarmonyReturns"/>) and "tryFirst" (v1.18 «Сначала сам», plan item 4, <see cref="TryFirstHints"/>),
/// the key and harmony lanes read once for both. How a move is matched or a hint said belongs there, not here; its own
/// class keeps those types out of <see cref="OpenPiece"/>'s coupling.
/// </summary>
internal static class SelectionHarmony
{
    /// <summary>
    /// Where else the selection's harmony is heard (null for fewer than two chords) and the hints of «Сам», both in the key
    /// shown (<paramref name="view"/>, as the signs), notes named as <paramref name="naming"/> asks ("letters",
    /// "syllables"; by the language when null, as the roll's), with the doubt of the notes they rest on.
    /// </summary>
    public static (MotifFact? Returns, IReadOnlyList<MotifFact> TryFirst) Read(SessionPiece state, KeyView view, MotifSelection selection, string? naming)
    {
        NoteDoubt doubt = state.Doubt();
        // The key and harmony lanes alone, the chords on recognised notes still to check unclear (as the map's).
        OwnReading own = state.Project.OwnReading.Moved(view.Semitones);
        PieceDna harmony = doubt.On(PieceDna.HarmonyOf(view.Notes, state.Piece.Meter, view.Keys, state.Piece.End, own));
        MotifFact? returns = HarmonyReturns.Fact(harmony, view.Notes, selection.FirstBar, selection.LastBar, state.Structure.Own, state.Words, own);
        Note[] chosen = MotifAnalyzer.Chosen(view.Notes, selection);
        NoteNaming names = NoteNames.For(naming, state.Words);
        OwnSupports supports = state.Supports();
        return (returns is null ? null : supports.On(returns, selection.Span), supports.On(TryFirstHints.Of(chosen, selection, state.Piece.Meter, harmony, doubt, names, state.Words), selection.Span));
    }
}