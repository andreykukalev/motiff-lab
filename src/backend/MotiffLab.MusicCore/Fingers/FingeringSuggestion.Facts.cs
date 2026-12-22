using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Fingers;

/// <summary>The trade-off line and the facts of each strategy, in Russian or English, from what the engine computed alone.</summary>
internal sealed partial record FingeringSuggestion
{
    /// <summary>A step of the way that costs this much or more is awkward: even the cheapest way pays for it.</summary>
    public const long Awkward = 15;

    /// <summary>The most bars a fact names one by one.</summary>
    private const int NamedBars = 6;

    /// <summary>«Подобрано приложением для руки среднего размера»: who chose the fingers, for which hand.</summary>
    public string Basis(Words words) => Size switch
    {
        HandSize.Small => words.T("Chosen by the app for a small hand.", "Подобрано приложением для небольшой руки."),
        HandSize.Large => words.T("Chosen by the app for a large hand.", "Подобрано приложением для большой руки."),
        _ => words.T("Chosen by the app for a medium-sized hand.", "Подобрано приложением для руки среднего размера."),
    };

    /// <summary>«Руки определены приложением, проверьте», when they were; null when every hand is the score's or the player's.</summary>
    public string? HandsNote(Words words) => HandsInferred ? words.T("The hands were worked out by the app: check them.", "Руки определены приложением, проверьте.") : null;

    /// <summary>
    /// The strategy's trade-off in a line: «2 подкладывания первого пальца, 1 смена позиции (т. 5), растяжка на октаву (т. 7)».
    /// </summary>
    public static string Summary(StrategyFingering strategy, MeterMap meter, Words words)
    {
        ArgumentNullException.ThrowIfNull(strategy);
        IReadOnlyList<FingerEvent> events = strategy.Events;
        var parts = new List<string>();
        int unders = events.Count(static paid => paid.Rule == FingerRule.ThumbUnder);
        int overs = events.Count(static paid => paid.Rule == FingerRule.CrossOver);
        FingerEvent[] shifts = Shifts(events);
        if (unders > 0)
        {
            parts.Add(words.T($"{unders} {(unders == 1 ? "thumb-under" : "thumb-unders")}", $"{unders} {Words.RussianForm(unders, "подкладывание", "подкладывания", "подкладываний")} первого пальца"));
        }

        if (overs > 0)
        {
            parts.Add(words.T($"{overs} {(overs == 1 ? "crossing" : "crossings")} over the thumb", $"{overs} {Words.RussianForm(overs, "перекладывание", "перекладывания", "перекладываний")} через первый"));
        }

        if (shifts.Length > 0)
        {
            parts.Add(words.T(
                $"{shifts.Length} {(shifts.Length == 1 ? "position shift" : "position shifts")} ({Bars(shifts, meter, words, brief: true)})",
                $"{shifts.Length} {Words.RussianForm(shifts.Length, "смена", "смены", "смен")} позиции ({Bars(shifts, meter, words, brief: true)})"));
        }

        if (Widest(events) is { } widest)
        {
            parts.Add(words.T(
                $"a stretch of {words.IntervalBy(widest.Size)} ({Bars([widest], meter, words, brief: true)})",
                $"растяжка на {words.IntervalBy(widest.Size)} ({Bars([widest], meter, words, brief: true)})"));
        }

        return parts.Count == 0
            ? words.T("No thumb passings, position shifts or stretches.", "Без подкладываний, смен позиции и растяжек.")
            : Words.Capitalize(string.Join(", ", parts)) + ".";
    }

    /// <summary>
    /// The strategy's facts, ids <c>fingering.*</c>: the thumb's passings and crossings (<c>.passings</c>), the position
    /// shifts (<c>.shifts</c>), the widest stretch (<c>.stretch</c>), the awkward places (<c>.awkward</c>), the player's
    /// fingers kept (<c>.own</c>); each with the notes it is about.
    /// </summary>
    public IReadOnlyList<PlacedFact> Facts(StrategyFingering strategy, IReadOnlyList<Note> notes, MeterMap meter, Words words)
    {
        Dictionary<string, Note> byId = notes.ToDictionary(static note => note.Id, StringComparer.Ordinal);
        FactPlace Place(string label, IEnumerable<string> ids) => FactPlace.Of(label, ids.Select(id => byId[id]));
        ArgumentNullException.ThrowIfNull(strategy);
        IReadOnlyList<FingerEvent> events = strategy.Events;
        var facts = new List<PlacedFact>();
        FingerEvent[] passings = [.. events.Where(static paid => paid.Rule is FingerRule.ThumbUnder or FingerRule.CrossOver)];
        if (passings.Length > 0)
        {
            facts.Add(new PlacedFact(
                "fingering.passings",
                words.T(
                    $"The thumb passes under or a finger crosses over it {passings.Length} {(passings.Length == 1 ? "time" : "times")}: {Bars(passings, meter, words)}.",
                    $"Подкладывание первого пальца или перекладывание через него: {words.Count(passings.Length, "time", "times", "раз", "раза", "раз")}, {Bars(passings, meter, words)}."),
                [.. passings.Select(paid => Place(paid.Rule == FingerRule.ThumbUnder ? words.T("thumb-under", "подкладывание") : words.T("crossing over the thumb", "перекладывание"), paid.NoteIds))]));
        }

        FingerEvent[] shifts = Shifts(events);
        if (shifts.Length > 0)
        {
            facts.Add(new PlacedFact(
                "fingering.shifts",
                words.T(
                    $"The hand moves to another position {shifts.Length} {(shifts.Length == 1 ? "time" : "times")}: {Bars(shifts, meter, words)}.",
                    $"Рука меняет позицию: {words.Count(shifts.Length, "time", "times", "раз", "раза", "раз")}, {Bars(shifts, meter, words)}."),
                [.. shifts.Select(paid => Place(words.T("position shift", "смена позиции"), paid.NoteIds))]));
        }

        if (Widest(events) is { } widest)
        {
            int bar = meter.BarAt(widest.At).Number;
            facts.Add(new PlacedFact(
                "fingering.stretch",
                words.T($"The widest stretch is {words.IntervalBy(widest.Size)}, in bar {bar}.", $"Самая большая растяжка — на {words.IntervalBy(widest.Size)}, в такте {bar}."),
                [Place(words.T("stretch", "растяжка"), widest.NoteIds)]));
        }

        FingeringStep[] awkward = [.. strategy.Hands.SelectMany(static hand => hand.Steps).Where(static step => step.Cost >= Awkward).OrderBy(static step => step.At)];
        if (awkward.Length > 0)
        {
            int[] bars = [.. awkward.Select(step => meter.BarAt(step.At).Number).Distinct()];
            facts.Add(new PlacedFact(
                "fingering.awkward",
                words.T(
                    $"Awkward even this way: {words.Bars(words.BarRuns(bars, NamedBars), bars.Length == 1)}.",
                    $"Неудобно даже так: {words.Bars(words.BarRuns(bars, NamedBars), bars.Length == 1)}."),
                [.. awkward.Select(step => Place(words.T("awkward", "неудобно"), step.NoteIds))]));
        }

        string[] own = [.. strategy.Fingers.Keys.Where(Own.Contains)];
        if (own.Length > 0)
        {
            facts.Add(new PlacedFact(
                "fingering.own",
                words.T(
                    $"Your fingers on {own.Length} {(own.Length == 1 ? "note are" : "notes are")} kept; the rest is worked out around them.",
                    $"Ваши пальцы на {own.Length} {Words.RussianForm(own.Length, "ноте", "нотах", "нотах")} оставлены, остальное подобрано вокруг них."),
                []));
        }

        return facts;
    }

    /// <summary>The hand's moves to another position: a key out of reach, or the same finger on another key.</summary>
    private static FingerEvent[] Shifts(IReadOnlyList<FingerEvent> events) => [.. events.Where(static paid => paid.Rule is FingerRule.Shift or FingerRule.SameFinger)];

    /// <summary>
    /// The notes where a strategy's digit is written (2.0, brief 4.10.22: «цифры стоят только в опорных точках», the rest
    /// the musician finds): where each hand starts in the passage, and the notes of every position shift, passing of the
    /// thumb, crossing over it and stretch beyond comfortable the way takes.
    /// </summary>
    public static IReadOnlySet<string> KeyPoints(StrategyFingering strategy)
    {
        ArgumentNullException.ThrowIfNull(strategy);
        var points = new HashSet<string>(StringComparer.Ordinal);
        foreach (HandFingering hand in strategy.Hands)
        {
            points.UnionWith(hand.Steps.Count > 0 ? hand.Steps[0].NoteIds : []);
            points.UnionWith(hand.Events
                .Where(static paid => paid.Rule is FingerRule.Shift or FingerRule.SameFinger or FingerRule.ThumbUnder or FingerRule.CrossOver or FingerRule.WidePassing or FingerRule.Stretch)
                .SelectMany(static paid => paid.NoteIds));
        }

        return points;
    }

    /// <summary>The widest stretch beyond comfortable the way takes, the first of the widest; null for none.</summary>
    private static FingerEvent? Widest(IReadOnlyList<FingerEvent> events) =>
        events.Where(static paid => paid.Rule == FingerRule.Stretch).OrderByDescending(static paid => paid.Size).FirstOrDefault();

    /// <summary>"bars 3 and 5" (or "т. 3, 5" brief); "такты 3 и 5": the bars the events are in.</summary>
    private static string Bars(IEnumerable<FingerEvent> events, MeterMap meter, Words words, bool brief = false)
    {
        int[] bars = [.. events.Select(paid => meter.BarAt(paid.At).Number).Distinct().Order()];
        string numbers = words.BarRuns(bars, NamedBars);
        return brief ? words.T(bars.Length == 1 ? $"bar {numbers}" : $"bars {numbers}", $"т. {numbers}") : words.Bars(numbers, bars.Length == 1);
    }
}