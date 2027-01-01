namespace MotiffLab.MusicCore;

/// <summary>
/// The words of music the sentences of the core share, each written once (W1.8, D14): bars and their
/// numbers, their runs, intervals, key signatures, the English article and count, and a list cut short. The
/// sentences that use them stay with what they say; these never measure, they only name.
/// </summary>
public readonly partial record struct Words
{
    private static readonly string[] s_intervals =
    [
        "words.interval.unison",
        "words.interval.minorSecond",
        "words.interval.majorSecond",
        "words.interval.minorThird",
        "words.interval.majorThird",
        "words.interval.fourth",
        "words.interval.tritone",
        "words.interval.fifth",
        "words.interval.minorSixth",
        "words.interval.majorSixth",
        "words.interval.minorSeventh",
        "words.interval.majorSeventh",
    ];

    // The same intervals as a distance: "a minor 3rd"; «малую терцию», after «на».
    private static readonly string[] s_intervalsBy =
    [
        "words.interval.by.unison",
        "words.interval.by.minorSecond",
        "words.interval.by.majorSecond",
        "words.interval.by.minorThird",
        "words.interval.by.majorThird",
        "words.interval.by.fourth",
        "words.interval.by.tritone",
        "words.interval.by.fifth",
        "words.interval.by.minorSixth",
        "words.interval.by.majorSixth",
        "words.interval.by.minorSeventh",
        "words.interval.by.majorSeventh",
    ];

    /// <summary>"3", "1–8": a bar number, or a run of bars.</summary>
    internal static string Range(int first, int last) => first == last ? $"{first}" : $"{first}–{last}";

    /// <summary>Runs of consecutive numbers, in order: 1, 2, 5 gives (1, 2) and (5, 5).</summary>
    internal static List<(int First, int Last)> Runs(IReadOnlyList<int> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        var runs = new List<(int First, int Last)>();
        for (int i = 0; i < bars.Count;)
        {
            int j = i;
            while (j + 1 < bars.Count && bars[j + 1] == bars[j] + 1)
            {
                j++;
            }

            runs.Add((bars[i], bars[j]));
            i = j + 1;
        }

        return runs;
    }

    /// <summary>"bar 3", "bars 1–8"; "такт 3", "такты 1–8".</summary>
    internal string Bars(int first, int last) => Bars(Range(first, last), first == last);

    /// <summary>"bar 3", "bars 2, 6"; "такт 3", "такты 2, 6": the bars' numbers as written, one bar or more.</summary>
    internal string Bars(string numbers, bool one) =>
        Say("words.bars", ("one", one), ("numbers", numbers));

    /// <summary>"in bar 5", "in bars 5–6"; "в такте 5", "в тактах 5–6".</summary>
    internal string InBars(int first, int last) => InBars(Range(first, last), first == last);

    /// <summary>"in bars 1–2, 5 and 9"; "в тактах 1–2, 5 и 9": the bars' numbers as written, one bar or more.</summary>
    internal string InBars(string numbers, bool one) => Say("words.inBars", ("one", one), ("numbers", numbers));

    /// <summary>"bar 5", "bars 5–6, 9"; "такте 5", "тактах 5–6, 9": the Russian in the prepositional, after «в».</summary>
    internal string BarsPrepositional(string numbers, bool one) =>
        Say("words.barsPrepositional", ("one", one), ("numbers", numbers));

    /// <summary>"34–36, 40 and 2 more": the bars in runs, in order, the list cut after <paramref name="max"/> runs (the guitar's and the fingering's facts).</summary>
    internal string BarRuns(IReadOnlyList<int> bars, int max)
    {
        string[] runs = [.. Runs([.. bars.Distinct().Order()]).Select(static run => Range(run.First, run.Last))];
        return JoinedUpTo(runs, max);
    }

    /// <summary>"a, b and c"; past <paramref name="max"/> items "a, b and 3 more".</summary>
    internal string JoinedUpTo(IReadOnlyList<string> items, int max) => items.Count <= max ? Joined(items) : Listed(items, max, ", ", " ");

    /// <summary>"bar 15", "bars 15–16"; "такта 15", "тактов 15–16": the Russian in the genitive.</summary>
    internal string BarsGenitive(int first, int last) =>
        Say("words.barsGenitive", ("one", first == last), ("numbers", Range(first, last)));

    /// <summary>"minor 3rd", "octave and a major 2nd", "2 octaves"; "малая терция", "октава и большая секунда", "2 октавы".</summary>
    internal string IntervalName(int semitones)
    {
        int size = Math.Abs(semitones), octaves = size / 12;
        return Interval(octaves, octaves == 0 ? "" : Say("words.interval.octaves", ("octaves", octaves)), size % 12, s_intervals);
    }

    /// <summary>The interval as a distance inside a sentence: "a minor 3rd", "an octave"; «малую терцию», after «на» («на малую терцию выше»).</summary>
    internal string IntervalBy(int semitones)
    {
        int size = Math.Abs(semitones), octaves = size / 12;
        return Interval(octaves, octaves == 0 ? "" : Say("words.interval.by.octaves", ("octaves", octaves)), size % 12, s_intervalsBy);
    }

    private string Interval(int octaves, string said, int rest, string[] names) => octaves == 0 ? Say(names[rest])
        : rest == 0 ? said
        : Say("words.interval.and", ("octaves", said), ("rest", Say(names[rest])), ("restBy", Say(s_intervalsBy[rest])));

    /// <summary>A key signature in a sentence: "no sharps or flats", "3 sharps"; "без диезов и бемолей", "3 диеза".</summary>
    internal string Accidentals(int fifths) => fifths == 0 ? Say("words.accidentals.none") : SharpsOrFlats(fifths);

    /// <summary>A key signature as a label: "no sharps or flats", "2 flats"; "без знаков", "2 бемоля".</summary>
    internal string AccidentalsLabel(int fifths) => fifths == 0 ? Say("words.accidentals.noneLabel") : SharpsOrFlats(fifths);

    private string SharpsOrFlats(int fifths) => fifths > 0
        ? Say("words.accidentals.sharps", ("count", fifths))
        : Say("words.accidentals.flats", ("count", -fifths));

    /// <summary>"a minor 3rd", "an octave", "a unison", "2 octaves": the English noun with its indefinite article.</summary>
    internal static string WithArticle(string noun) => noun[0] switch
    {
        >= '0' and <= '9' => noun,
        _ when noun.StartsWith("uni", StringComparison.Ordinal) => "a " + noun,
        'a' or 'e' or 'i' or 'o' or 'u' => "an " + noun,
        _ => "a " + noun,
    };

    /// <summary>"1 note", "3 notes": an English count, for a sentence written in English only.</summary>
    internal static string EnglishCount(int count, string one, string many) => $"{count} {(count == 1 ? one : many)}";

    /// <summary>
    /// The items joined by <paramref name="separator"/>, the list cut after <paramref name="max"/> with how many more:
    /// "a, b and 3 more"; "a, b и ещё 3". <paramref name="beforeMore"/> goes before the "and".
    /// </summary>
    internal string Listed(IReadOnlyList<string> items, int max, string separator, string beforeMore) =>
        items.Count <= max
            ? string.Join(separator, items)
            : Say("words.andMore", ("items", $"{string.Join(separator, items.Take(max))}{beforeMore}"), ("count", items.Count - max));
}