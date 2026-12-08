using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// understand's "tryFirst" (v1.18 «Сначала сам», plan item 4): the hints of «Сам» music-core words, read in the key shown and
/// handed to <see cref="TryFirstHints"/>. Which hints there are and how they are said belongs there, not here.
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// The hints for <paramref name="selection"/> in the key shown (<paramref name="view"/>), notes named as the request's
    /// "naming" asks ("letters", "syllables"; by the language when left out, as the roll's), with the doubt of the notes they rest on.
    /// </summary>
    private IReadOnlyList<MotifFact> TryFirst(Request request, PieceDna harmony, KeyView view, MotifSelection selection)
    {
        Note[] chosen = MotifAnalyzer.Chosen(view.Notes, selection);
        NoteNaming naming = NoteNames.For(request.Text("naming"), Words);
        return State.Doubt().On(TryFirstHints.Of(chosen, selection, Piece.Meter, harmony, naming, Words), selection);
    }
}
