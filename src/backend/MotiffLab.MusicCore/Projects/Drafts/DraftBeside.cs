namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// «Запись рядом» (brief 4.10.8; canvas DR-12, B-36): the place's own stretch of a recording of the piece, lying under what
/// is written: heard as its sound, or read as the notes the app recognised in it. It is no try: nothing is changed in it,
/// put into the piece or made from it. The draft keeps only where to look, never the sound or the notes.
/// </summary>
/// <param name="Original">The recording's original, by id, of this piece.</param>
internal sealed record DraftBeside(string Original)
{
    /// <summary>In place of a variant's id: this row, where the sheet shows its notes.</summary>
    public const string Row = "recording";

    /// <summary>The stretch as the musician set it, in milliseconds; null where the app finds it by the recognised notes, if there are any.</summary>
    public (long From, long To)? Milliseconds
    {
        get;
        init => field = value is not var (from, to) || (from >= 0 && to > from) ? value : throw new ArgumentOutOfRangeException(nameof(Milliseconds), value, "A stretch runs forward from 0.");
    }

    /// <summary>Shown as the recognised notes, not as the sound.</summary>
    public bool Notes { get; init; }
}
