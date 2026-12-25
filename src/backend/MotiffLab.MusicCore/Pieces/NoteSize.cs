namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// How large the notes of a printed page are: the height of a staff and the length of a line of notes, in millimetres to a
/// hundredth, so that the app can engrave the same bars in the same line without their notes running into each other.
/// </summary>
/// <param name="Staff">The height of a staff's five lines.</param>
/// <param name="Line">The length of a full line of notes, from its left end to its right.</param>
public sealed record NoteSize(decimal Staff, decimal Line)
{
    /// <summary>The size measured, or null when it cannot be one: no number, a staff under 1 or over 50 mm, or a line shorter than ten staves are high.</summary>
    public static NoteSize? Of(double staff, double line) =>
        staff is >= 1 and <= 50 && line >= 10 * staff && line <= 2000 ? new NoteSize(Rounded(staff), Rounded(line)) : null;

    /// <summary>To a hundredth, with no zero after it: a size written into the piece and read again is written the same.</summary>
    private static decimal Rounded(double value) => (decimal)Math.Round(value, 2, MidpointRounding.AwayFromZero);
}