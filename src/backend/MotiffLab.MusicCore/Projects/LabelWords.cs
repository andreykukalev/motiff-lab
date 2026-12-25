using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects;

/// <summary>A label's word the musician has put on a place, kept whether a place still carries it (brief 4.11.10).</summary>
/// <param name="Name">The word as the musician wrote it, cleaned as a label is (<see cref="PlaceLabels.Clean"/>).</param>
/// <param name="At">When it was put on a place last.</param>
internal sealed record LabelWord(string Name, DateTimeOffset At)
{
    public string Name { get; } = PlaceLabels.Clean(Name) ?? throw new ArgumentException("A label has a name.", nameof(Name));

    /// <summary>The fields of the entry this build does not know (a later build's), written back after its own (0026 S6).</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];

    /// <summary>What the word is known by whatever its spelling (<see cref="PlaceLabels.Key"/>).</summary>
    public string Key => PlaceLabels.Key(Name);

    public bool Equals(LabelWord? other) => other is not null && Name == other.Name && At == other.At && Unknown.SequenceEqual(other.Unknown);

    public override int GetHashCode() => HashCode.Combine(Name, At);
}

/// <summary>
/// The words of the musician's labels, kept in a file of their own beside the project files (<see cref="LabelWordsFile"/>;
/// decision record 0044): a label no place carries stays offered until the musician deletes it (brief 4.11.10). Where a
/// label is stands in the pieces' files alone (<see cref="LabelCatalogue"/>). Each edit is pure and answers the same words
/// when it changes nothing; ones read from a later version (<see cref="IsReadOnly"/>) are never saved.
/// </summary>
internal sealed record LabelWords
{
    /// <summary>No words: before the musician puts a label.</summary>
    public static LabelWords None { get; } = new();

    /// <summary>The words in the order they were first put, no two one label.</summary>
    public IReadOnlyList<LabelWord> All { get; init; } = [];

    /// <summary>The top-level fields this build does not know (a later build's), written back after its own.</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];

    /// <summary>The version and "minReader" of a file a later build wrote, read read-only; null for one of this build.</summary>
    public NewerFile? Newer { get; init; }

    public bool IsReadOnly => Newer is not null;

    public bool Equals(LabelWords? other) =>
        other is not null && All.SequenceEqual(other.All) && Unknown.SequenceEqual(other.Unknown) && Newer == other.Newer;

    public override int GetHashCode() => HashCode.Combine(All.Count, Unknown.Count, Newer);

    /// <summary>The words with those of <paramref name="used"/>, labels that places carry or carried: a new one at the end, a known one with the later time.</summary>
    public LabelWords With(IEnumerable<LabelWord> used)
    {
        ArgumentNullException.ThrowIfNull(used);
        List<LabelWord> all = [.. All];
        foreach (LabelWord word in used)
        {
            int known = all.FindIndex(each => each.Key == word.Key);
            if (known < 0)
            {
                all.Add(word);
            }
            else if (all[known].At < word.At)
            {
                all[known] = all[known] with { At = word.At };
            }
        }

        return all.SequenceEqual(All) ? this : this with { All = all };
    }

    /// <summary>The word <paramref name="from"/> as <paramref name="to"/>; onto another word the two are one, with the later time.</summary>
    /// <exception cref="ArgumentException">The new name is blank.</exception>
    public LabelWords Renamed(string from, string to)
    {
        string key = PlaceLabels.Key(from), into = PlaceLabels.Key(to);
        if (All.FirstOrDefault(word => word.Key == key) is not { } renamed)
        {
            return this;
        }

        DateTimeOffset at = All.Where(word => word.Key == key || word.Key == into).Max(static word => word.At);
        return this with { All = [.. All.Where(word => word.Key == key || word.Key != into).Select(word => word.Key == key ? new LabelWord(to, at) { Unknown = renamed.Unknown } : word)] };
    }

    /// <summary>The words without <paramref name="name"/>.</summary>
    public LabelWords Deleted(string name)
    {
        string key = PlaceLabels.Key(name);
        return All.Any(word => word.Key == key) ? this with { All = [.. All.Where(word => word.Key != key)] } : this;
    }
}