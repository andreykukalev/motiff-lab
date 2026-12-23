using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Assistant.Observations;

/// <summary>
/// One of the musician's own observations about music (brief 4.14.9; decision record 0045, section 7): their words, common
/// to all pieces. An idea kept in a piece is another thing (<see cref="Observation"/>).
/// </summary>
/// <param name="Id">"obs_" and 32 hex digits, random (<see cref="IdSource"/>), so two devices never make one id.</param>
/// <param name="Text">What the musician wrote or said, its ends trimmed, its line breaks kept (<see cref="OwnObservations.Clean"/>).</param>
/// <param name="CreatedAt">When it was written: the date the list shows.</param>
/// <param name="UpdatedAt">When its words last changed; <paramref name="CreatedAt"/> until they do.</param>
internal sealed record OwnObservation(string Id, string Text, DateTimeOffset CreatedAt, DateTimeOffset UpdatedAt)
{
    /// <summary>The fields of the entry this build does not know (a later build's, such as its piece and place), written back after its own (0026 S6).</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];

    public bool Equals(OwnObservation? other) =>
        other is not null && Id == other.Id && Text == other.Text && CreatedAt == other.CreatedAt && UpdatedAt == other.UpdatedAt && Unknown.SequenceEqual(other.Unknown);

    public override int GetHashCode() => HashCode.Combine(Id, Text, CreatedAt, UpdatedAt);
}

/// <summary>
/// The musician's own observations about music (brief 4.14.9; decision record 0045, section 7), kept in a file of their own
/// beside the project files (<see cref="ObservationsFile"/>), with no AI, sign-in or network. Each edit is pure and answers
/// the observations it makes; ones read from a later version (<see cref="IsReadOnly"/>) are never saved. Nothing here
/// counts, grades or concludes anything from them, and nothing is written but what the musician wrote.
/// </summary>
internal sealed record OwnObservations
{
    public const string IdPrefix = "obs_";

    /// <summary>No observations: before the musician writes one.</summary>
    public static OwnObservations None { get; } = new();

    /// <summary>The observations in the order they were written, as the file keeps them.</summary>
    public IReadOnlyList<OwnObservation> All { get; init; } = [];

    /// <summary>The top-level fields this build does not know (a later build's), written back after its own.</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];

    /// <summary>The version and "minReader" of a file a later build wrote, read read-only; null for one of this build.</summary>
    public NewerFile? Newer { get; init; }

    public bool IsReadOnly => Newer is not null;

    /// <summary>The observations as the list shows them: the latest written first (canvas B-155); an edit moves none.</summary>
    public IEnumerable<OwnObservation> Latest => All.Reverse().OrderByDescending(static observation => observation.CreatedAt);

    public bool Equals(OwnObservations? other) =>
        other is not null && All.SequenceEqual(other.All) && Unknown.SequenceEqual(other.Unknown) && Newer == other.Newer;

    public override int GetHashCode() => HashCode.Combine(All.Count, Unknown.Count, Newer);

    /// <summary>The words as they are kept: the ends trimmed, every line break one "\n"; null when nothing is left.</summary>
    public static string? Clean(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        string trimmed = text.ReplaceLineEndings("\n").Trim();
        return trimmed.Length > 0 ? trimmed : null;
    }

    public OwnObservation? Find(string id) => All.FirstOrDefault(observation => observation.Id == id);

    /// <summary>A new observation, written at <paramref name="now"/>.</summary>
    /// <exception cref="ArgumentException">There are no words.</exception>
    public (OwnObservations Observations, string Id) Added(string text, DateTimeOffset now, IdSource ids)
    {
        ArgumentNullException.ThrowIfNull(ids);
        var observation = new OwnObservation(ids.Next(IdPrefix, All.Select(static each => each.Id)), Words(text), now, now);
        return (this with { All = [.. All, observation] }, observation.Id);
    }

    /// <summary>The observation in other words, changed at <paramref name="now"/>; the same words change nothing.</summary>
    /// <exception cref="ArgumentException">There are no words.</exception>
    /// <exception cref="KeyNotFoundException">No observation has the id.</exception>
    public OwnObservations Edited(string id, string text, DateTimeOffset now)
    {
        string words = Words(text);
        OwnObservation observation = Get(id);
        return words == observation.Text
            ? this
            : this with { All = [.. All.Select(each => each.Id == id ? each with { Text = words, UpdatedAt = now } : each)] };
    }

    /// <summary>The observation deleted.</summary>
    /// <exception cref="KeyNotFoundException">No observation has the id.</exception>
    public OwnObservations Deleted(string id)
    {
        OwnObservation gone = Get(id);
        return this with { All = [.. All.Where(observation => observation.Id != gone.Id)] };
    }

    /// <summary>One deleted put back whole, with its id, times and unknown fields; nothing changes when it is there.</summary>
    public OwnObservations Restored(OwnObservation observation)
    {
        ArgumentNullException.ThrowIfNull(observation);
        return Find(observation.Id) is not null ? this : this with { All = [.. All, observation] };
    }

    private OwnObservation Get(string id) => Find(id) ?? throw new KeyNotFoundException($"There is no observation \"{id}\".");

    private static string Words(string text) => Clean(text) ?? throw new ArgumentException("An observation needs words.", nameof(text));
}