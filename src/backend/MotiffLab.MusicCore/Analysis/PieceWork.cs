using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What the map says first about the work in a piece (<see cref="PieceWork"/>).</summary>
public enum WorkVerdict
{
    /// <summary>Half the bars or more repeat earlier ones (never for notes heard in a recording): less to learn than it seems.</summary>
    Less,

    /// <summary>One main place holds the work.</summary>
    One,

    /// <summary>Two or three main places.</summary>
    Several,

    /// <summary>Only smaller places, none main.</summary>
    Smaller,

    /// <summary>No place at all: no jump, fast run, travel, dense chords or cross rhythm.</summary>
    Even,
}

/// <summary>
/// How much work the piece holds and where (v1.15 «Полоса работы», the first row of «Знакомство»): the places of work
/// (<see cref="WorkPlaces"/>), one verdict over them and the repeats, and the words the map shows, the designer's templates
/// (product/research/difficulty-2026-12-07, variant 3). Notes heard in a recording are never «less than
/// it seems»: a played repeat never matches exactly, so repeats are not counted there. A piece of fewer than
/// <see cref="FewestBars"/> bars has none. The rule and every word are here; the iPad only draws them. Pure.
/// </summary>
/// <param name="RepeatsCounted">The new and repeated bars mean something: false for notes heard in a recording.</param>
public sealed partial record PieceWork(WorkVerdict Verdict, IReadOnlyList<WorkPlace> Places, bool RepeatsCounted)
{
    /// <summary>A piece shorter than this has too little to say: no strip.</summary>
    public const int FewestBars = 8;

    /// <summary>The smaller places the line names before «и ещё N».</summary>
    private const int MostSmallerNamed = 4;

    /// <summary>The verdict's lead, said in bold: "Less to learn than it seems:"; «Учить меньше, чем кажется:».</summary>
    public string Head { get; init; } = "";

    /// <summary>The rest of the verdict: "41 new bars of 106, the rest repeats; no hand jumps anywhere. The work is in two places, both in the right hand."</summary>
    public string Text { get; init; } = "";

    /// <summary>"Smaller: bar 23 · right, 2 jumps; bar 49 · left, 1 jump"; empty where every place is main or there is none.</summary>
    public string Smaller { get; init; } = "";

    /// <summary>What to doubt, each a sentence: hands the app guessed in a place; notes heard in a recording.</summary>
    public IReadOnlyList<string> Caveats { get; init; } = [];

    /// <summary>«Как посчитано»: what is counted, with the thresholds, and what is not judged.</summary>
    public string Basis { get; init; } = "";

    /// <summary>The memo's line: "Work: bars 31–37, 79–81 · 41 new bars of 106"; the repeats left out for a recording.</summary>
    public string Memo { get; init; } = "";

    /// <summary>The main places, numbered 1 to <see cref="WorkPlaces.MostMain"/> in time order.</summary>
    public IReadOnlyList<WorkPlace> Main => [.. Places.Where(static place => place.Main)];

    /// <summary>
    /// The work in <paramref name="dna"/>'s bars of <paramref name="notes"/> at the piece's usual tempo
    /// (<see cref="TempoProfile.Usual"/>); null for fewer than <see cref="FewestBars"/> bars or none.
    /// </summary>
    /// <param name="own">The musician's phrases, whose names name the places; an unnamed one is its bars.</param>
    /// <param name="heard">The notes were heard in a recording (<c>Transcribed.IsHeard</c>): repeats are not counted.</param>
    public static PieceWork? Of(PieceDna dna, IReadOnlyList<Note> notes, MeterMap meter, int tempoTenths, OwnPhrases own, bool heard, Words w)
    {
        ArgumentNullException.ThrowIfNull(dna);
        ArgumentNullException.ThrowIfNull(own);
        int bars = dna.LastBar - dna.FirstBar + 1;
        if (notes.Count == 0 || bars < FewestBars)
        {
            return null;
        }

        WorkPlace[] places = [.. WorkPlaces.Of(notes, meter, tempoTenths).Select(place => place with
        {
            Bars = Words.Capitalize(w.Bars(place.FirstBar, place.LastBar)),
            Place = own.NameOf(place.Span) ?? "",
            What = What(place, w),
            Short = Short(place, own.NameOf(place.Span), w),
        })];
        WorkPlace[] main = [.. places.Where(static place => place.Main)];
        WorkPlace[] smaller = [.. places.Where(static place => !place.Main)];
        int fresh = dna.NewMaterialBars.Count;
        bool less = !heard && fresh * 2 <= bars;
        WorkVerdict verdict = less ? WorkVerdict.Less
            : main.Length == 1 ? WorkVerdict.One
            : main.Length > 1 ? WorkVerdict.Several
            : smaller.Length > 0 ? WorkVerdict.Smaller
            : WorkVerdict.Even;
        (string head, string text) = Said(verdict, main, smaller, places.Any(static place => place.Kinds.Contains(WorkKind.Leaps)), (fresh, bars), w);
        return new PieceWork(verdict, places, !heard)
        {
            Head = head,
            Text = text,
            Smaller = smaller.Length == 0 ? "" : w.Say("analysis.pieceWork.smaller", ("value", w.Listed([.. smaller.Select(static place => place.Short)], MostSmallerNamed, "; ", " "))),
            Caveats = [.. CaveatsOf(places, heard, w)],
            Basis = BasisOf(heard, w),
            Memo = MemoOf(main, heard ? null : (fresh, bars), w),
        };
    }

    private static (string Head, string Text) Said(WorkVerdict verdict, WorkPlace[] main, WorkPlace[] smaller, bool jumps, (int Fresh, int Bars) repeats, Words w)
    {
        string besides = main.Length > 0 && smaller.Length > 0
            ? w.Say("analysis.pieceWork.smallerPlacesBesides", ("smallerCount", smaller.Length))
            : "";
        return verdict switch
        {
            WorkVerdict.Less => (w.Say("analysis.pieceWork.lessToLearnThanIt"), Less(main, smaller, jumps, repeats, w) + besides),
            WorkVerdict.One => (w.Say("analysis.pieceWork.theWorkIsInOne"), $"{One(main[0], w)}{besides}"),
            WorkVerdict.Several => (w.Say("analysis.pieceWork.theWorkIsInPlacesList", ("number", Number(main.Length, w))), $"{w.Bars(w.Joined(Ranges(main)), false)}{AllIn(main, w)}.{besides}"),
            WorkVerdict.Smaller => (
                w.Say("analysis.pieceWork.noBigWorkPlaces"),
                w.Say("analysis.pieceWork.onlySmallerOnes", ("smallerCount", smaller.Length), ("bars", w.Bars(Listed(smaller, w), smaller.Length == 1)))),
            _ => (
                w.Say("analysis.pieceWork.anEvenPiece"),
                w.Say("analysis.pieceWork.noHandJumpsNoFast")),
        };
    }

    /// <summary>"41 new bars of 106, the rest repeats; no hand jumps anywhere. The work is in two places, both in the right hand."</summary>
    private static string Less(WorkPlace[] main, WorkPlace[] smaller, bool jumps, (int Fresh, int Bars) repeats, Words w)
    {
        string said = w.Say("analysis.pieceWork.theRestRepeats", ("newOf", NewOf(repeats, w)), ("jumps", jumps));
        if (main.Length > 0)
        {
            Hand? one = OneHand(main);
            bool left = one is Hand.Left;
            string hand = one is null ? "" : main.Length switch
            {
                1 => w.Say("analysis.pieceWork.inTheLeftHand", ("left", left)),
                2 => w.Say("analysis.pieceWork.bothInTheLeftHand", ("left", left)),
                _ => w.Say("analysis.pieceWork.allInTheLeftHand", ("left", left)),
            };
            return w.Say("analysis.pieceWork.theWorkIsInPlaces", ("said", said), ("number", Number(main.Length, w)), ("mainCount", main.Length), ("hand", hand));
        }

        return smaller.Length == 0 ? said
            : w.Say("analysis.pieceWork.noBigWorkPlacesSmaller", ("said", said), ("smallerCount", smaller.Length));
    }

    /// <summary>"the left hand jumps in bars 31–37."; «левая рука прыгает в тактах 31–37.»</summary>
    private static string One(WorkPlace place, Words w)
    {
        string where = w.InBars(place.FirstBar, place.LastBar);
        if (place.Lead[0].Kind == WorkKind.CrossRhythm)
        {
            return w.Say("analysis.pieceWork.theHandsDivideTheBeat", ("where", where));
        }

        bool both = place.Hands.Count > 1;
        string who = both ? w.Say("analysis.pieceWork.bothHands") : w.Say("analysis.pieceWork.theHand", ("handName", HandName(place.Hands[0], w)));
        string does = place.Lead[0].Kind switch
        {
            WorkKind.Leaps => both ? w.Say("analysis.pieceWork.jump") : w.Say("analysis.pieceWork.jumps"),
            WorkKind.Fast => both ? w.Say("analysis.pieceWork.playFastNotes") : w.Say("analysis.pieceWork.playsFastNotes"),
            WorkKind.Dense => both ? w.Say("analysis.pieceWork.playDenseChords") : w.Say("analysis.pieceWork.playsDenseChords"),
            _ => both ? w.Say("analysis.pieceWork.travelFar") : w.Say("analysis.pieceWork.travelsFar"),
        };
        return $"{who} {does} {where}.";
    }

    /// <summary>", both in the right hand"; «, оба — правой рукой»: where every main place is one hand's.</summary>
    private static string AllIn(WorkPlace[] main, Words w) => OneHand(main) is { } hand
        ? w.Say("analysis.pieceWork.bothInThe", ("sameMainCount", main.Length == 2), ("handName", HandName(hand, w)), ("isLeft", hand == Hand.Left))
        : "";

    /// <summary>
    /// "the right hand runs in thirty-second-notes down and back, about 10 notes a second"; «правая поднимается на 3 октавы и
    /// чистую квинту»; «левая рука: 3 прыжка, самый большой — на октаву»; with both hands, the one its words are about named.
    /// </summary>
    internal static string What(WorkPlace place, Words w)
    {
        IReadOnlyList<WorkEvent> lead = place.Lead;
        WorkEvent first = lead[0];
        if (first.Kind == WorkKind.CrossRhythm)
        {
            return Cross(first, w);
        }

        string what = first.Kind == WorkKind.Leaps
            ? $"{HandName(first.Hand, w)}: {HandLeaps.What(lead.Sum(static e => e.Count), lead.Max(static e => e.Size), w)}"
            : w.Say(
                "analysis.pieceWork.theHandDoes", ("handName", HandName(first.Hand, w)),
                ("value", first.Kind switch { WorkKind.Fast => Run(lead, w), WorkKind.Dense => Dense(lead, w), _ => Travel(lead, w) }),
                ("isLeft", first.Hand == Hand.Left));
        return place.Hands.Count > 1 ? w.Say("analysis.pieceWork.bothHandsDo", ("what", what)) : what;
    }

    /// <summary>"plays dense chords, the widest an octave and a major 3rd"; «играет плотные аккорды, самый широкий — октава и большая терция».</summary>
    private static string Dense(IReadOnlyList<WorkEvent> lead, Words w)
    {
        int widest = lead.Max(static e => e.Size);
        return widest >= WorkPlaces.DenseSemitones
            ? w.Say("analysis.pieceWork.playsDenseChordsTheWidest", ("intervalBy", w.IntervalBy(widest)), ("intervalName", w.IntervalName(widest)))
            : w.Say("analysis.pieceWork.playsChordsOfNotesOr", ("denseNotes", WorkPlaces.DenseNotes));
    }

    /// <summary>"the hands divide the beat differently — three against two, the threes in the right hand"; «руки делят долю по-разному — три против двух, триоли в правой».</summary>
    private static string Cross(WorkEvent cross, Words w)
    {
        string against = cross.Against == 4 ? w.Say("analysis.pieceWork.four") : w.Say("analysis.pieceWork.two");
        string hand = cross.Hand == Hand.Left ? w.Say("analysis.pieceWork.ofTheLeft") : w.Say("analysis.pieceWork.ofTheRight");
        return w.Say("analysis.pieceWork.theHandsDivideTheBeatDifferently", ("against", against), ("hand", hand));
    }

    /// <summary>"runs in thirty-second-notes down and back, about 10 notes a second"; «бежит тридцать вторыми вниз и обратно, около 10 нот в секунду».</summary>
    private static string Run(IReadOnlyList<WorkEvent> lead, Words w)
    {
        long step = lead.GroupBy(static e => e.Step).OrderByDescending(static group => group.Count()).ThenBy(static group => group.Key).First().Key;
        string value = MotifAnalyzer.InValues(step, w) is { } named ? " " + named : "";
        string shape = WorkPlaces.ShapeOf([.. lead.SelectMany(static e => e.Line)]) switch
        {
            WorkShape.Still => w.Say("analysis.pieceWork.withinOnePosition"),
            WorkShape.Up => w.Say("analysis.melody.up"),
            WorkShape.Down => w.Say("analysis.melody.down"),
            WorkShape.UpAndBack => w.Say("analysis.pieceWork.upAndBack"),
            _ => w.Say("analysis.pieceWork.downAndBack"),
        };
        int rate = lead.Max(static e => e.Size);
        return w.Say("analysis.pieceWork.runsAboutNotesASecond", ("value", value), ("shape", shape), ("rate", rate));
    }

    /// <summary>"climbs 3 octaves and a perfect 5th"; «поднимается на 3 октавы и чистую квинту», «опускается на 2 октавы и возвращается».</summary>
    private static string Travel(IReadOnlyList<WorkEvent> lead, Words w)
    {
        string span = w.IntervalBy(lead.Max(static e => e.High) - lead.Min(static e => e.Low));
        return WorkPlaces.ShapeOf([.. lead.SelectMany(static e => e.Line)]) switch
        {
            WorkShape.Down => w.Say("analysis.pieceWork.falls", ("span", span)),
            WorkShape.UpAndBack => w.Say("analysis.pieceWork.climbsAndComesBack", ("span", span)),
            WorkShape.DownAndBack => w.Say("analysis.pieceWork.fallsAndComesBack", ("span", span)),
            _ => w.Say("analysis.pieceWork.climbs", ("span", span)),
        };
    }

    /// <summary>"bar 23 · right, 2 jumps"; «такт 23 · правая, 2 прыжка»; "Theme: right, 2 jumps · bar 23" where the musician named the place.</summary>
    private static string Short(WorkPlace place, string? name, Words w)
    {
        IReadOnlyList<WorkEvent> lead = place.Lead;
        string hand = place.Hands.Count > 1 ? w.Say("analysis.pieceWork.both")
            : place.Hands[0] == Hand.Left ? w.Say("analysis.pieceWork.left") : w.Say("analysis.pieceWork.right");
        string what = lead[0].Kind switch
        {
            WorkKind.Leaps => w.Say("analysis.pieceWork.jumpsCounted", ("sum", lead.Sum(static e => e.Count))),
            WorkKind.Fast => w.Say("analysis.pieceWork.fastNotes"),
            WorkKind.Dense => w.Say("analysis.pieceWork.denseChords"),
            WorkKind.CrossRhythm => w.Say("analysis.pieceWork.threeAgainst", ("four", lead[0].Against == 4)),
            _ => w.Say("analysis.pieceWork.travelOf", ("intervalBy", w.IntervalBy(lead.Max(static e => e.High) - lead.Min(static e => e.Low)))),
        };
        string bars = w.Bars(place.FirstBar, place.LastBar);
        return name is not null ? $"{name}: {hand}, {what} · {bars}" : $"{bars} · {hand}, {what}";
    }

    private static IEnumerable<string> CaveatsOf(WorkPlace[] places, bool heard, Words w)
    {
        if (places.Any(static place => place.Inferred))
        {
            yield return w.Say("analysis.pieceWork.theHandsWereWorkedOut");
        }

        if (heard)
        {
            yield return w.Say("analysis.pieceWork.theNotesWereHeardIn");
        }
    }

    private static string BasisOf(bool heard, Words w)
    {
        string counted = Counted(w);
        string repeats = heard
            ? w.Say("analysis.pieceWork.repeatsAreNotCountedA")
            : w.Say("analysis.pieceWork.repeatsAreCountedBarBy");
        return w.Say("analysis.pieceWork.countedAPlaceIsNumbered", ("counted", counted), ("mainCount", WorkPlaces.MainCount), ("repeats", repeats));
    }

    /// <summary>What the places of work count, with the thresholds: the strip's «Как посчитано» and the selection's «Где трудно».</summary>
    private static string Counted(Words w) => w.Say(
        "analysis.pieceWork.handJumpsOfAnOctave", ("runOnsets", WorkPlaces.RunOnsets), ("fastPerSecond", WorkPlaces.FastPerSecond),
        ("travelOnsets", WorkPlaces.TravelOnsets), ("denseNotes", WorkPlaces.DenseNotes), ("denseOnsets", WorkPlaces.DenseOnsets), ("crossBeats", WorkPlaces.CrossBeats));

    /// <summary>"Work: bars 31–37, 79–81 · 41 new bars of 106"; «Работа: такты 31–37, 79–81 · 41 новый такт из 106».</summary>
    private static string MemoOf(WorkPlace[] main, (int Fresh, int Bars)? repeats, Words w)
    {
        var parts = new List<string>();
        if (main.Length > 0)
        {
            parts.Add(w.Say("analysis.pieceWork.work", ("bars", w.Bars(string.Join(", ", Ranges(main)), main.Length == 1 && main[0].FirstBar == main[0].LastBar))));
        }

        if (repeats is { } counted)
        {
            string fresh = NewOf(counted, w);
            parts.Add(parts.Count == 0 ? Words.Capitalize(fresh) : fresh);
        }

        return string.Join(" · ", parts);
    }

    /// <summary>"41 new bars of 106"; «41 новый такт из 106».</summary>
    private static string NewOf((int Fresh, int Bars) repeats, Words w) =>
        w.Say("analysis.pieceWork.newBarsOf", ("fresh", repeats.Fresh), ("bars", repeats.Bars));

    private static string[] Ranges(IEnumerable<WorkPlace> places) => [.. places.Select(static place => Words.Range(place.FirstBar, place.LastBar))];

    private static string Listed(WorkPlace[] places, Words w) => w.Listed(Ranges(places), MostSmallerNamed, ", ", " ");

    /// <summary>The hand every place is measured in alone, when they share one.</summary>
    private static Hand? OneHand(WorkPlace[] places) =>
        places.SelectMany(static place => place.Hands).Distinct().ToArray() is [var hand] ? hand : null;

    private static string HandName(Hand hand, Words w) => hand == Hand.Left ? w.Say("analysis.pieceWork.leftHand") : w.Say("analysis.pieceWork.rightHand");

    /// <summary>"one", "two", "three"; «одном», «двух», «трёх» (after «в»).</summary>
    private static string Number(int count, Words w) => count switch
    {
        1 => w.Say("analysis.pieceWork.one"),
        2 => w.Say("analysis.pieceWork.two"),
        _ => w.Say("analysis.pieceWork.three"),
    };
}