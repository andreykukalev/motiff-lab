using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What one hand plays in a bar, by the figure a musician names (<see cref="HandFigures"/>).</summary>
internal enum FigureKind
{
    /// <summary>Every onset a chord of two notes or more, not octaves: the chord struck or held.</summary>
    Chords,

    /// <summary>Octaves, struck together or one note after the other.</summary>
    Octaves,

    /// <summary>The left hand on one note, held or struck again.</summary>
    OneNote,

    /// <summary>The right hand on one long note in the bar.</summary>
    Held,

    /// <summary>The right hand striking one note again and again.</summary>
    Repeated,

    /// <summary>The left hand back and forth between a root and the fifth above it.</summary>
    RootFifth,

    /// <summary>A low note, then a chord above it, in turn.</summary>
    BassChord,

    /// <summary>In each group of three beats, a low note, then a chord above it twice: the waltz's bass (v1.17).</summary>
    Waltz,

    /// <summary>Low, high, middle, high, again: the Alberti bass.</summary>
    Alberti,

    /// <summary>The notes of a chord one after the other, mostly by leaps.</summary>
    Broken,

    /// <summary>Four notes or more by step, one way.</summary>
    Scale,

    /// <summary>A line mostly by step.</summary>
    Steps,

    /// <summary>A line mostly by leaps that is no chord.</summary>
    Leaps,
}

/// <summary>A hand's figure in a bar: its kind and, for a broken chord or a scale, which way it goes.</summary>
internal readonly record struct Figure(FigureKind Kind, WorkShape Way = WorkShape.Still);

/// <summary>
/// «Из каких кусков» (v1.16 plan item 1, lead decision 4): what each hand plays in the selection, bar by bar, by the figure a
/// musician names it, consecutive bars with the same figure joined: «Левая: разложенный аккорд вверх, по аккорду на такт:
/// Am → E → Am». The hands are the ones the staves show (<see cref="StaffHands"/>), over the whole piece, the app's guess
/// where the file gives none (the fact says so); a hand two tracks share says nothing. A bar's chord is the one it holds
/// longest (<see cref="BarChord"/>) named by its triad as a move names it (<see cref="ChordProgressions.Triad"/>),
/// said only where every bar's chord is clear; a melody heard again a bar later moved is a sequence, as the motif rules find
/// it (<see cref="StructureAnalyzer.FindRecurrences"/>). A bar whose figure the rules cannot name (voices, a mixed texture) has
/// no line and breaks the run: never a guess. At most <see cref="MostPerHand"/> lines a hand, a both-hands line counting in each,
/// over the most bars: four at most. Pure.
/// </summary>
internal static class HandFigures
{
    /// <summary>The fact's id in the character lens.</summary>
    public const string FactId = "character.figures";

    /// <summary>The lines a hand says at most, over the most bars, a both-hands line counting in each hand: so the row holds four lines at most (lead decision 4).</summary>
    public const int MostPerHand = 2;

    /// <summary>The chords a line names at most as a move: more would be a list, not a move.</summary>
    private const int MostChords = 4;

    /// <summary>A run of bars where one hand (or both, <c>Hand</c> null) plays one figure, with its notes and its words.</summary>
    private sealed record Run(Hand? Hand, Figure Figure, int FirstBar, int LastBar, List<Note> Notes)
    {
        public string Text { get; set; } = "";
    }

    /// <summary>
    /// The selection's fact (lens Character) naming each hand's figures in <paramref name="chosen"/>, a place each line;
    /// null where no figure can be named. Inferred where some note's hand is the app's guess, else detected.
    /// </summary>
    /// <param name="hands">Each note's hand by id, as the piece's staves show it (<see cref="StaffHands.Of"/>).</param>
    /// <param name="chords">The selection's chords in time order (<see cref="HarmonyAnalysis.Chords"/>).</param>
    /// <param name="key">The key the chords are spelt in; C major when null.</param>
    public static MotifFact? Fact(IReadOnlyList<Note> chosen, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, IReadOnlyList<ChordSpan> chords, MusicalKey? key, Words w)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(hands);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(chords);
        List<Run> runs = [.. Runs(chosen, hands, meter, Hand.Right), .. Runs(chosen, hands, meter, Hand.Left)];
        if (runs.Count == 0)
        {
            return null;
        }

        runs = Together(runs);
        foreach (Run run in runs)
        {
            run.Text = Line(run, chosen, meter, chords, key ?? MusicalKey.CMajor, w);
        }

        IGrouping<(Hand?, string), Run>[] lines = Said(runs);
        runs = [.. lines.SelectMany(static line => line)];
        bool inferred = runs.Any(static run => run.Notes.Any(StaffHands.IsInferred));
        string basis = w.T(
            "Read hand by hand and bar by bar: chords struck together, octaves, one bass note, root and fifth, bass and chord, waltz bass, Alberti bass, a broken chord, a scale, repeated notes, a melody by step or in leaps; bars with the same figure joined. A bar's chord is the one it holds longest, named by its triad and said only where every bar's chord is clear. A bar whose figure these rules do not name, such as voices, has no line.",
            "По каждой руке и такту: аккорды разом, октавы, бас одной нотой, бас с квинтой, бас и аккорд, вальсовый бас, альбертиев бас, разложенный аккорд, гамма, повторяющиеся ноты, мелодия по ступеням или скачками; такты с одинаковым рисунком собраны вместе. Аккорд такта — тот, что звучит в нём дольше всех, назван по трезвучию и сказан, только если уверенно найден в каждом такте. Такт, рисунок которого эти правила не называют (например, голоса), без строки.");
        return new MotifFact(
            FactId,
            FactLens.Character,
            inferred ? FactCertainty.Inferred : FactCertainty.Detected,
            string.Join("; ", lines.Select(static line => line.Key.Item2)) + ".",
            inferred ? $"{basis} {w.T("The hands were worked out by the app: check them.", "Руки определены приложением, проверьте.")}" : basis)
        {
            Places = [.. lines.Select(line => FactPlace.Of(line.Key.Item2, line.SelectMany(static run => run.Notes)) with
            {
                Bars = w.Bars(string.Join(", ", line.Select(static run => Words.Range(run.FirstBar, run.LastBar))), line.Count() == 1 && line.First().FirstBar == line.First().LastBar),
            })],
        };
    }

    /// <summary>
    /// The lines said: a hand's runs in the same words, apart, are one line over their bars («Левая: аккорды целиком · такты
    /// 32–33, 35–36»). The lines over the most bars are said first, the earlier on a tie, while each hand says at most
    /// <see cref="MostPerHand"/>, a both-hands line counting in each; so four lines at most. Each hand's lines in time order,
    /// both hands first.
    /// </summary>
    private static IGrouping<(Hand?, string), Run>[] Said(List<Run> runs)
    {
        IGrouping<(Hand? Hand, string Text), Run>[] lines = [.. runs.GroupBy(static run => (run.Hand, run.Text))];
        var said = new HashSet<IGrouping<(Hand?, string), Run>>();
        var count = new Dictionary<Hand, int> { [Hand.Right] = 0, [Hand.Left] = 0 };
        foreach (IGrouping<(Hand? Hand, string Text), Run> line in lines
            .OrderByDescending(static line => line.Sum(static run => run.LastBar - run.FirstBar + 1)).ThenBy(static line => line.First().FirstBar))
        {
            Hand[] its = line.Key.Hand is { } one ? [one] : [Hand.Right, Hand.Left];
            if (its.All(hand => count[hand] < MostPerHand))
            {
                said.Add(line);
                Array.ForEach(its, hand => count[hand]++);
            }
        }

        return [.. lines.Where(said.Contains).GroupBy(static line => line.Key.Hand).SelectMany(static hand => hand.OrderBy(static line => line.First().FirstBar))];
    }

    /// <summary>
    /// One hand's runs in time order: each bar's figure, consecutive bars with the same one joined. None where the hand's
    /// notes come from two tracks.
    /// </summary>
    private static List<Run> Runs(IReadOnlyList<Note> chosen, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, Hand hand)
    {
        Note[] notes = [.. chosen.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand)];
        if (notes.Length == 0 || notes.Select(static note => note.Track).Distinct().Count() > 1)
        {
            return [];
        }

        var runs = new List<Run>();
        foreach (IGrouping<int, Note> bar in notes.GroupBy(note => meter.BarAt(note.Span.Onset).Number).OrderBy(static bar => bar.Key))
        {
            Figure? figure = Of(HandLeaps.Struck(bar), hand, meter.GetBar(bar.Key));
            if (figure is not { } named)
            {
                continue;
            }

            if (runs.Count > 0 && runs[^1].Figure == named && runs[^1].LastBar == bar.Key - 1)
            {
                runs[^1] = runs[^1] with { LastBar = bar.Key };
                runs[^1].Notes.AddRange(bar);
            }
            else
            {
                runs.Add(new Run(hand, named, bar.Key, bar.Key, [.. bar]));
            }
        }

        return runs;
    }

    /// <summary>A right-hand and a left-hand run of the same figure over the same bars said once, for both hands, first.</summary>
    private static List<Run> Together(List<Run> runs)
    {
        Run[] both = [.. runs.Where(right => right.Hand == Hand.Right && runs.Any(left => left.Hand == Hand.Left && Same(left, right)))
            .Select(right => new Run(null, right.Figure, right.FirstBar, right.LastBar, [.. right.Notes, .. runs.First(left => left.Hand == Hand.Left && Same(left, right)).Notes]))];
        return [.. both, .. runs.Where(run => !both.Any(joined => Same(joined, run)))];
    }

    private static bool Same(Run a, Run b) => a.Figure == b.Figure && a.FirstBar == b.FirstBar && a.LastBar == b.LastBar;

    /// <summary>
    /// The figure of one hand's onsets in a bar (<see cref="HandLeaps.Struck"/>): chords or octaves where every onset is a
    /// chord; a bass and a chord in turn, or the waltz's bass where the bar is given; else the line of its outer notes (the
    /// top for the right hand, the bottom for the left) where at most a third of its onsets are chords; null for anything else.
    /// </summary>
    internal static Figure? Of(Note[][] struck, Hand hand, Bar? bar = null)
    {
        if (struck.Length == 0)
        {
            return null;
        }

        int chords = struck.Count(static group => Pitches(group).Length > 1);
        if (chords == struck.Length)
        {
            return struck.All(static group => Pitches(group) is [var low, var high] && high - low == 12) ? new Figure(FigureKind.Octaves) : new Figure(FigureKind.Chords);
        }

        if (chords * 3 > struck.Length)
        {
            return BassAndChord(struck) ? new Figure(FigureKind.BassChord)
                : bar is { } inBar && Waltz(struck, inBar) ? new Figure(FigureKind.Waltz)
                : null;
        }

        return Line([.. struck.Select(group => hand == Hand.Left ? Pitches(group)[0] : Pitches(group)[^1])], hand);
    }

    private static int[] Pitches(Note[] group) => [.. group.Select(static note => note.Pitch.MidiNumber).Distinct().Order()];

    /// <summary>A single low note, then a chord above it, again: never two single notes in a row, and as many chords as notes or more.</summary>
    private static bool BassAndChord(Note[][] struck)
    {
        for (int i = 0; i < struck.Length; i++)
        {
            int[] now = Pitches(struck[i]);
            bool single = now.Length == 1;
            if (single == (i % 2 == 1) || (single && i + 1 < struck.Length && Pitches(struck[i + 1])[0] <= now[0]))
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>
    /// The waltz's bass (v1.17 plan item 4в): a bar in three (3/4, 3/8) or compound (6/8, 9/8, 12/8) whose onsets fall in
    /// groups of three beats (of the bar, or of a felt pulse, <see cref="FeltPulse"/>), each a single note on the group's
    /// first beat, then a chord above it on the second and on the third.
    /// </summary>
    private static bool Waltz(Note[][] struck, Bar bar)
    {
        TimeSignature signature = bar.Signature;
        if (struck.Length == 0 || struck.Length % 3 != 0 || (signature.Numerator != 3 && !FeltPulse.IsCompound(signature)))
        {
            return false;
        }

        long group = signature.Numerator == 3 ? signature.BarTicks : FeltPulse.Ticks(signature);
        for (int i = 0; i < struck.Length; i += 3)
        {
            int[] bass = Pitches(struck[i]);
            long start = struck[i][0].Span.Onset.Value - bar.Span.Onset.Value;
            bool inTurn = Enumerable.Range(0, 3).All(beat => Math.Abs(struck[i + beat][0].Span.Onset.Value - bar.Span.Onset.Value - start - (beat * signature.BeatTicks)) <= HandInference.ChordWindow);
            if (bass.Length != 1 || start % group != 0 || !inTurn
                || Pitches(struck[i + 1]) is not [var low, _, ..] || low <= bass[0]
                || Pitches(struck[i + 2]) is not [var other, _, ..] || other <= bass[0])
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>The figure of a line of single notes, one a onset.</summary>
    private static Figure? Line(int[] line, Hand hand)
    {
        int distinct = line.Distinct().Count();
        if (distinct == 1)
        {
            return new Figure(hand == Hand.Left ? FigureKind.OneNote : line.Length == 1 ? FigureKind.Held : FigureKind.Repeated);
        }

        int[] classes = [.. line.Select(static pitch => pitch % 12).Distinct()];
        bool monotone = Monotone(line);
        if (distinct == 2 && line.Max() - line.Min() == 12 && !monotone)
        {
            return new Figure(FigureKind.Octaves);
        }

        if (classes.Length == 2 && Fifth(line) && (!monotone || (hand == Hand.Left && line.Length == 2)))
        {
            return new Figure(FigureKind.RootFifth);
        }

        if (Alberti(line))
        {
            return new Figure(FigureKind.Alberti);
        }

        return Melodic(line, classes.Length, monotone);
    }

    /// <summary>A broken chord, a scale, a melody by step or in leaps; null for a line none of them names.</summary>
    private static Figure? Melodic(int[] line, int classes, bool monotone)
    {
        int[] moves = [.. line.Zip(line.Skip(1), static (a, b) => b - a)];
        int leaps = moves.Count(MotifAnalyzer.IsLeap);
        if (line.Length >= 3 && MotifAnalyzer.MostlyByLeaps(moves) && classes <= 4)
        {
            return new Figure(FigureKind.Broken, WorkPlaces.ShapeOf(line));
        }

        if (line.Length >= 4 && monotone && leaps == 0)
        {
            return new Figure(FigureKind.Scale, moves[0] > 0 ? WorkShape.Up : WorkShape.Down);
        }

        return (moves.Length - leaps) * 10 >= moves.Length * 6 ? new Figure(FigureKind.Steps)
            : leaps * 2 >= moves.Length ? new Figure(FigureKind.Leaps)
            : null;
    }

    /// <summary>Every move one way.</summary>
    private static bool Monotone(int[] line) =>
        line.Zip(line.Skip(1), static (a, b) => Math.Sign(b - a)).Distinct().ToArray() is [1] or [-1];

    /// <summary>The line's two pitch classes are its lowest note's and the fifth above it.</summary>
    private static bool Fifth(int[] line) => line.Any(pitch => (pitch - line.Min() + 120) % 12 == 7);

    /// <summary>Low, high, middle, high in every whole four notes, the low under the middle under the high.</summary>
    private static bool Alberti(int[] line) =>
        line.Length >= 4 && line.Chunk(4).Where(static four => four.Length == 4).All(static four => four[0] < four[2] && four[2] < four[1] && four[1] == four[3]);

    /// <summary>"Left hand: broken chord up, a chord a bar: Am → E → Am"; «Левая: разложенный аккорд вверх, по аккорду на такт: Am → E → Am».</summary>
    private static string Line(Run run, IReadOnlyList<Note> chosen, MeterMap meter, IReadOnlyList<ChordSpan> chords, MusicalKey key, Words w)
    {
        string who = run.Hand switch
        {
            Hand.Right => w.T("Right hand", "Правая"),
            Hand.Left => w.T("Left hand", "Левая"),
            _ => w.T("Both hands", "Обе руки"),
        };
        string after = run.Figure.Kind is FigureKind.Steps or FigureKind.Leaps or FigureKind.Scale or FigureKind.Held or FigureKind.Repeated
            ? Sequence(run, chosen, meter, w)
            : Moves(run, chosen, meter, chords, key, w);
        return $"{who}: {Named(run.Figure, run.Hand, w)}{after}";
    }

    /// <summary>The figure in words: «разложенный аккорд вверх», "Alberti bass".</summary>
    private static string Named(Figure figure, Hand? hand, Words w) => figure.Kind switch
    {
        FigureKind.Chords => w.T("chords struck together", "аккорды целиком"),
        FigureKind.Octaves => hand == Hand.Left ? w.T("bass in octaves", "бас октавами") : w.T("octaves", "октавы"),
        FigureKind.OneNote => w.T("one bass note", "бас одной нотой"),
        FigureKind.Held => w.T("a long note", "долгая нота"),
        FigureKind.Repeated => w.T("repeated notes", "повторяющиеся ноты"),
        FigureKind.RootFifth => w.T("bass with root and fifth", "бас с квинтой"),
        FigureKind.BassChord => w.T("bass note, then a chord", "бас и аккорд"),
        FigureKind.Waltz => w.T("waltz bass (a bass note, then the chord twice)", "вальсовый бас (бас, потом аккорд дважды)"),
        FigureKind.Alberti => w.T("Alberti bass", "альбертиев бас"),
        FigureKind.Broken => w.T("broken chord", "разложенный аккорд") + Way(figure.Way, w),
        FigureKind.Scale => w.T("scale", "гамма") + Way(figure.Way, w),
        FigureKind.Steps => w.T("melody by step", "мелодия по ступеням"),
        _ => w.T("melody in leaps", "мелодия скачками"),
    };

    private static string Way(WorkShape way, Words w) => way switch
    {
        WorkShape.Up => w.T(" up", " вверх"),
        WorkShape.Down => w.T(" down", " вниз"),
        WorkShape.UpAndBack => w.T(" up and back", " вверх и обратно"),
        WorkShape.DownAndBack => w.T(" down and back", " вниз и обратно"),
        _ => "",
    };

    /// <summary>
    /// The run's chords as a move: ", a chord a bar: Am → E → Am" where each bar holds one and the next differs; " — Am"
    /// for one; empty where a bar's chord is unclear or missing, or the move would name more than <see cref="MostChords"/>.
    /// </summary>
    private static string Moves(Run run, IReadOnlyList<Note> chosen, MeterMap meter, IReadOnlyList<ChordSpan> chords, MusicalKey key, Words w)
    {
        var named = new List<string>();
        for (int bar = run.FirstBar; bar <= run.LastBar; bar++)
        {
            if (BarChord.Of(chords, chosen, meter.GetBar(bar).Span) is not { IsUncertain: false } chord)
            {
                return "";
            }

            named.Add(ChordProgressions.Triad(chord.Chord).Symbol(key));
        }

        bool eachBar = named.Count > 1 && named.Zip(named.Skip(1)).All(static pair => pair.First != pair.Second);
        string[] moves = [.. named.Where((symbol, i) => i == 0 || symbol != named[i - 1])];
        return moves.Length > MostChords ? ""
            : moves.Length == 1 ? $" — {moves[0]}"
            : (eachBar ? w.T(", a chord a bar: ", ", по аккорду на такт: ") : ": ") + string.Join(" → ", moves);
    }

    /// <summary>
    /// "; then the same figure a step lower" where the run's first bar is heard again in the next bar of the selection moved
    /// by less than an octave (<see cref="StructureAnalyzer.FindRecurrences"/>); empty otherwise.
    /// </summary>
    private static string Sequence(Run run, IReadOnlyList<Note> chosen, MeterMap meter, Words w)
    {
        Note[] line = [.. StructureAnalyzer.Line(chosen.Where(note => run.Notes.Contains(note) || meter.BarAt(note.Span.Onset).Number == run.LastBar + 1).Where(note => note.Track == run.Notes[0].Track))];
        Note[] cell = [.. line.Where(note => meter.BarAt(note.Span.Onset).Number == run.FirstBar)];
        if (cell.Length < StructureAnalyzer.MinNotesForRecurrence)
        {
            return "";
        }

        Tick next = meter.GetBar(run.FirstBar + 1).Span.Onset;
        if (StructureAnalyzer.FindRecurrences(line, cell, meter).FirstOrDefault(found => found.Span.Onset == next && found.Transposition != 0 && Math.Abs(found.Transposition) < 12) is not { } moved)
        {
            return "";
        }

        int by = Math.Abs(moved.Transposition);
        string interval = by <= 2 ? w.T("a step", "на ступень") : w.IsRussian ? $"на {w.IntervalBy(by)}" : w.IntervalBy(by);
        return moved.Transposition < 0
            ? w.T($"; then the same figure {interval} lower", $"; дальше тот же рисунок {interval} ниже")
            : w.T($"; then the same figure {interval} higher", $"; дальше тот же рисунок {interval} выше");
    }
}