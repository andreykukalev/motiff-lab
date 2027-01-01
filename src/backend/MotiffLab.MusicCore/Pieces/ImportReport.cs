namespace MotiffLab.MusicCore.Pieces;

/// <summary>What an importer did with a source file, for the import report (S1-I8).</summary>
/// <param name="MeasureCount">Bars from the start of the piece to its end, counting a final partial bar.</param>
/// <remarks>
/// Issues are grouped by code and track with a count, so a large file gives a short report.
/// They appear in the order each kind of issue was first met, which is deterministic for a given
/// file. <see cref="ImportIssue.Text"/> gives them in the player's language (0018, preparation item 13), and <see cref="ImportIssue.Code"/> is the stable key for tests.
/// </remarks>
public sealed record ImportReport(
    string Format,
    int TrackCount,
    int NoteCount,
    int MeasureCount,
    IReadOnlyList<ImportIssue> Issues);

/// <summary>One kind of thing the importer rounded, assumed, repaired or dropped.</summary>
/// <param name="Track">Zero-based source track, or null when the issue concerns the whole file.</param>
/// <param name="Text">The issue in a language.</param>
public sealed record ImportIssue(ImportIssueKind Kind, string Code, int? Track, int Count, Func<Words, string> Text)
{
    /// <summary>The issue in plain English.</summary>
    public string Message => Text(Words.English);

    /// <summary>The same kind, place, count and words: how the words are made is no part of an issue.</summary>
    public bool Equals(ImportIssue? other) =>
        other is not null && (Kind, Code, Track, Count, Message) == (other.Kind, other.Code, other.Track, other.Count, other.Message);

    public override int GetHashCode() => HashCode.Combine(Kind, Code, Track, Count);

    /// <summary>"Track 2: …"; "Дорожка 2: …" for an issue of one track.</summary>
    internal static string OnTrack(int? track, string message, Words words) =>
        track is int index ? words.Say("pieces.importReport.track", ("index", index + 1), ("message", message)) : message;
}

public enum ImportIssueKind
{
    /// <summary>Source timing was rounded to the canonical grid (at most half a tick per boundary).</summary>
    Rounded,

    /// <summary>The source was silent or ambiguous and the importer chose a value; shown as a guess.</summary>
    Assumed,

    /// <summary>The source was malformed and the importer kept what it could read.</summary>
    Repaired,

    /// <summary>Source data that Stage 1 does not use was left out.</summary>
    Dropped,
}