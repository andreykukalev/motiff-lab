using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// understand's "signs" and "returns". The "signs" (v1.16 plan item 3, «Как читать эти знаки»): the signs the score draws in the selection's bars, read
/// from the notation music-core writes for them as `notation` writes the page (the request's "semitones" for the key shown,
/// the player's own fingers), so the list is what the player sees (<see cref="DrawnSigns"/>).
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// The signs drawn in <paramref name="selection"/>'s bars in the key shown (<paramref name="view"/>): an excerpt written from the bar before them, so a time signature
    /// or key signature changed at their first bar is seen as written there.
    /// </summary>
    private IReadOnlyList<DrawnSign> Signs(Request request, KeyView view, MotifSelection selection)
    {
        BarRange bars = BarRange.Of(Piece.Meter, selection.Span);
        // E-signs-3: the opening bar after a pickup shares its line, where the time signature stands.
        bool atStart = bars.FirstBar <= Piece.Meter.FirstBarNumber + (Piece.Meter.HasPickup ? 1 : 0);
        GeneratedNotation notation = Generate(
            view, view.Notes, Piece.End, "", Transcribed.IsHeard(Piece), readable: true,
            atStart ? bars : new BarRange(bars.FirstBar - 1, bars.LastBar), recording: true, fingers: WrittenFingers(request, own: view.Semitones == 0));
        return DrawnSigns.Of(notation.Mei, bars.FirstBar, bars.LastBar, atStart, Words);
    }

    /// <summary>
    /// understand's "returns" (v1.17 plan item 1, «Где ещё звучит эта гармония»): where else the selection's harmony is heard
    /// (<see cref="HarmonyReturns"/>), its chords named in the key shown (<paramref name="view"/>, as the signs), the chords on
    /// recognised notes still to check unclear (as the map's, <see cref="NoteDoubt.On(PieceDna)"/>); null for fewer than two chords.
    /// </summary>
    private MotifFact? HarmonyReturned(KeyView view, MotifSelection selection)
    {
        SessionPiece state = State;
        PieceDna map = state.Doubt().On(PieceDna.HarmonyOf(view.Notes, Piece.Meter, view.Keys, Piece.End, state.Structure.Sections));
        return HarmonyReturns.Fact(map, view.Notes, Piece.Meter, selection.FirstBar, selection.LastBar, Words);
    }
}
