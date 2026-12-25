using System.Globalization;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// Where a recording's bars came from when they were taken from the piece's working Notes (decision record 0037): the
/// Notes, the anchors the recording was aligned with them by, each written bar's number in the Notes, the key signatures
/// taken from them, how much of the recording matched and whether it sounds transposed. Everything here is inferred from
/// the Notes and says so (<see cref="Describe"/>); the notes heard keep their pitch, time and sound. Held by the grid it
/// shaped (<see cref="BarGrid.Reference"/>), so the bars, the beats and where they came from have one owner. Kept in the
/// project file since format 20 (the Notes entry's "frameReference", v1.8 item з-5), never worked out again on opening (0037,
/// section 4): a better algorithm later does not move notes already written, and removing the Notes leaves them as they are.
/// </summary>
public sealed record GridReference
{
    /// <param name="source">The Notes the frame was taken from, as the player knows them.</param>
    /// <param name="anchors">Where the Notes and the recording agree: a tick of the Notes and a time of the recording, in microseconds from the start of the stretch heard; in the order played, so a repeat goes back in the Notes.</param>
    /// <param name="numbers">Each written bar's number in the Notes, a pickup first; bars past the end are written by the recording.</param>
    public GridReference(string source, IReadOnlyList<Anchor> anchors, IReadOnlyList<GridBarNumber> numbers)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(source);
        ArgumentNullException.ThrowIfNull(anchors);
        ArgumentNullException.ThrowIfNull(numbers);
        Source = source;
        Anchors = [.. anchors];
        Numbers = [.. numbers];
    }

    /// <summary>The Notes' name as the player knew them when the frame was taken: the line of honesty names them so, even once they are removed.</summary>
    public string Source { get; }

    /// <summary>The reference Notes' id among the piece's Notes; null for a frame taken from Notes outside a piece (the measure).</summary>
    public string? Notes { get; init; }

    /// <summary>The fingerprint of the original the reference Notes were made from; null when they name none.</summary>
    public string? Sha256 { get; init; }

    public IReadOnlyList<Anchor> Anchors { get; }

    public IReadOnlyList<GridBarNumber> Numbers { get; init => field = [.. value]; }

    /// <summary>The share of the notes heard that matched the Notes, in percent.</summary>
    public int MatchedPercent { get; init; }

    /// <summary>How many semitones the recording sounds above the Notes (below when negative); nothing is moved for it.</summary>
    public int Transposed { get; init; }

    /// <summary>The key signatures taken from the Notes, at the ticks of the written bars; none when the recording is transposed.</summary>
    public IReadOnlyList<KeySignature> Keys { get; init; } = [];

    /// <summary>True when the bars were laid by the metre or pickup the player entered, which differ from the Notes': only the beats are the Notes'.</summary>
    public bool BarsEntered { get; init; }

    /// <summary>
    /// Each written bar's rhythm in the Notes (<see cref="BeatPlaces"/>), as <see cref="Numbers"/> counts them; null for a bar
    /// inserted, outside the Notes or laid by the player's metre, and none at all when the frame gives no rhythm.
    /// </summary>
    public IReadOnlyList<BeatPlaces?> Places { get; init; } = [];

    /// <summary>
    /// The notes heard that are likely overtones or other hearing errors (decision record 0037, section 7): in an anchored
    /// group of the Notes that has no such pitch, and quiet or over a louder note as the comparison judges them. Written
    /// grey, never removed; their ids.
    /// </summary>
    public IReadOnlyList<string> Overtones { get; init; } = [];

    /// <summary>Written bars outside the Notes: «вне опоры», on the recording's own grid.</summary>
    public int BarsOutside => Numbers.Count(number => number.Printed is null);

    /// <summary>Written bars the performer inserted: «12а».</summary>
    public int BarsInserted => Numbers.Count(number => number.Inserted > 0);

    /// <summary>
    /// Whether the written bar at <paramref name="index"/>, of the same bar of the Notes as the one before, is the rest of it
    /// and not its repeat: a frame of a file before version 27 wrote a bar printed longer than its signature as two or three.
    /// A bar played again has the same rhythm; the parts of one are told by theirs.
    /// </summary>
    internal bool IsRestOfBar(int index) => index < Places.Count && Places[index] is { } places && places != Places[index - 1];

    public bool Equals(GridReference? other) =>
        other is not null && Source == other.Source && Notes == other.Notes && Sha256 == other.Sha256 && Anchors.SequenceEqual(other.Anchors) && Numbers.SequenceEqual(other.Numbers)
        && MatchedPercent == other.MatchedPercent && Transposed == other.Transposed && Keys.SequenceEqual(other.Keys) && BarsEntered == other.BarsEntered
        && Places.SequenceEqual(other.Places) && Overtones.SequenceEqual(other.Overtones, StringComparer.Ordinal);

    public override int GetHashCode() => HashCode.Combine(Source, Anchors.Count, Numbers.Count, MatchedPercent, Transposed);

    /// <summary>The line of honesty: what was taken from the Notes, how many anchors, what was written by the recording.</summary>
    public string Describe(Words words)
    {
        var parts = new List<string>
        {
            BarsEntered
                ? words.T($"The beats follow the Notes «{Source}», {Anchors.Count} anchors; the bars as entered", $"Доли — по нотам «{Source}», опорных точек: {Anchors.Count}; такты — как введено")
                : words.T($"The bars, metre and beats were inferred from the Notes «{Source}», {Anchors.Count} anchors", $"Такты, размер и доли выведены из нот «{Source}», опорных точек: {Anchors.Count}"),
        };
        if (BarsOutside > 0)
        {
            parts.Add(words.T($"{words.Count(BarsOutside, "bar", "bars", "такт", "такта", "тактов")} written by the recording, outside the Notes",
                $"{words.Count(BarsOutside, "bar", "bars", "такт", "такта", "тактов")} по записи, вне опоры"));
        }

        if (BarsInserted > 0)
        {
            parts.Add(words.T($"{words.Count(BarsInserted, "bar", "bars", "такт", "такта", "тактов")} inserted", $"вставлено тактов: {BarsInserted}"));
        }

        if (Keys.Count > 0)
        {
            parts.Add(words.T("the key signatures from the Notes", "ключевые знаки из нот"));
        }

        if (Transposed != 0)
        {
            parts.Add(TransposedText(Transposed, words));
        }

        return string.Join("; ", parts) + ".";
    }

    /// <summary>The row of the notes' ⓘ that counts the grey notes, «Вероятных призвуков: 3 (серые)»; null when there are none.</summary>
    public string? OvertonesLine(Words words) => Overtones.Count == 0
        ? null
        : words.T($"Likely overtones: {Overtones.Count} (grey)", $"Вероятных призвуков: {Overtones.Count} (серые)");

    /// <summary>«запись на полтона выше нот»: how far the recording sounds from the Notes.</summary>
    public static string TransposedText(int semitones, Words words)
    {
        int by = Math.Abs(semitones);
        string interval = words.IsRussian
            ? (by == 1 ? "полтона" : $"{by} {Words.RussianForm(by, "полутон", "полутона", "полутонов")}")
            : (by == 1 ? "a semitone" : $"{by} semitones");
        return semitones > 0
            ? words.T($"the recording sounds {interval} higher than the Notes", $"запись на {interval} выше нот")
            : words.T($"the recording sounds {interval} lower than the Notes", $"запись на {interval} ниже нот");
    }
}

/// <summary>
/// A written bar's number in the Notes (decision record 0037): the Notes' own bar, or one the performer inserted after it,
/// «12а», «12б» (<paramref name="Inserted"/> 1, 2); <paramref name="Printed"/> null for a bar outside the Notes, written by
/// the recording. A pickup is bar 0.
/// </summary>
public readonly record struct GridBarNumber(int? Printed, int Inserted = 0)
{
    private const string RussianLetters = "абвгдежзиклмнопрстуфхцчшэюя";

    /// <summary>«12», «12а»; empty outside the Notes.</summary>
    public string Text(Words words)
    {
        if (Printed is not int number)
        {
            return "";
        }

        string printed = number.ToString(CultureInfo.InvariantCulture);
        if (Inserted == 0)
        {
            return printed;
        }

        int letter = (Inserted - 1) % RussianLetters.Length;
        return printed + (words.IsRussian ? RussianLetters[letter] : (char)('a' + (letter % 26)));
    }
}