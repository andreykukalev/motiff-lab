using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// understand's "signs" (v1.16 plan item 3, «Как читать эти знаки»): the signs the score draws in the selection's bars, read
/// from the notation music-core writes for them as `notation` writes the page (the request's "semitones" for the key shown),
/// so the list is what the page engraves; the fingers' digits are the app's layer over it, not the score's signs (<see cref="DrawnSigns"/>).
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// The signs drawn in <paramref name="selection"/>'s bars in the key shown (<paramref name="view"/>): an excerpt written
    /// from the bar before them, so a time signature or key signature changed at their first bar is seen as written there.
    /// </summary>
    private IReadOnlyList<DrawnSign> Signs(KeyView view, MotifSelection selection)
    {
        BarRange bars = BarRange.Of(Piece.Meter, selection.Span);
        // E-signs-3: the opening bar after a pickup shares its line, where the time signature stands.
        bool atStart = bars.FirstBar <= Piece.Meter.FirstBarNumber + (Piece.Meter.HasPickup ? 1 : 0);
        var style = new NotationStyle("", Transcribed.IsHeard(Piece), Readable: true) { Bars = atStart ? bars : new BarRange(bars.FirstBar - 1, bars.LastBar) };
        GeneratedNotation notation = PieceNotation.Whole(Piece, view, style, changed: true);
        return DrawnSigns.Of(notation.Mei, bars.FirstBar, bars.LastBar, atStart, Words);
    }
}