using MotiffLab.MusicCore.Events;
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
/// (product/research/difficulty-2026-12-07, variant 3) in both languages. Notes heard in a recording are never «less than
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
    /// <param name="heard">The notes were heard in a recording (<c>Transcribed.IsHeard</c>): repeats are not counted.</param>
    public static PieceWork? Of(PieceDna dna, IReadOnlyList<Note> notes, MeterMap meter, int tempoTenths, bool heard, Words w)
    {
        ArgumentNullException.ThrowIfNull(dna);
        int bars = dna.LastBar - dna.FirstBar + 1;
        if (notes.Count == 0 || bars < FewestBars)
        {
            return null;
        }

        IReadOnlyList<DnaSection> form = dna.Form;
        WorkPlace[] places = [.. WorkPlaces.Of(notes, meter, tempoTenths).Select(place => place with
        {
            Bars = Words.Capitalize(w.Bars(place.FirstBar, place.LastBar)),
            Place = FormPlaces.Name(form, place.Span, w),
            What = What(place, w),
            Short = Short(place, form, w),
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
        (string head, string text) = Said(verdict, (main, smaller, form), places.Any(static place => place.Kinds.Contains(WorkKind.Leaps)), (fresh, bars), w);
        return new PieceWork(verdict, places, !heard)
        {
            Head = head,
            Text = text,
            Smaller = smaller.Length == 0 ? "" : w.T("Smaller: ", "Поменьше: ") + w.Listed([.. smaller.Select(static place => place.Short)], MostSmallerNamed, "; ", " "),
            Caveats = [.. CaveatsOf(places, heard, w)],
            Basis = BasisOf(heard, w),
            Memo = MemoOf(main, form, heard ? null : (fresh, bars), w),
        };
    }

    private static (string Head, string Text) Said(WorkVerdict verdict, (WorkPlace[] Main, WorkPlace[] Smaller, IReadOnlyList<DnaSection> Form) places, bool jumps, (int Fresh, int Bars) repeats, Words w)
    {
        (WorkPlace[] main, WorkPlace[] smaller, IReadOnlyList<DnaSection> form) = places;
        string besides = main.Length > 0 && smaller.Length > 0
            ? " " + w.T($"{w.Count(smaller.Length, "smaller place", "smaller places", "", "", "")} besides.", $"Ещё {w.Count(smaller.Length, "", "", "место", "места", "мест")} поменьше.")
            : "";
        return verdict switch
        {
            WorkVerdict.Less => (w.T("Less to learn than it seems:", "Учить меньше, чем кажется:"), Less(main, smaller, jumps, repeats, w) + besides),
            WorkVerdict.One => (w.T("The work is in one place:", "Работа собрана в одном месте:"), $"{One(main[0], form, w)}{besides}"),
            WorkVerdict.Several => (w.T($"The work is in {Number(main.Length, w)} places:", $"Работа — в {Number(main.Length, w)} местах:"), $"{(form.Count > 0 ? Named(main, form, w) : w.Bars(w.Joined(Ranges(main)), false))}{AllIn(main, w)}.{besides}"),
            WorkVerdict.Smaller => (
                w.T("No big work places:", "Крупных мест работы нет:"),
                w.T($"only {w.Count(smaller.Length, "smaller one", "smaller ones", "", "", "")}, {SmallerWhere(smaller, form, w)}.", $"только {w.Count(smaller.Length, "", "", "место", "места", "мест")} поменьше, {SmallerWhere(smaller, form, w)}.")),
            _ => (
                w.T("An even piece:", "Ровная пьеса:"),
                w.T("no hand jumps, no fast runs, no hand travelling over an octave and a half in a bar, no dense chords, no beat the hands divide differently.", "прыжков, быстрых мест, перемещений руки дальше полутора октав за такт, плотных аккордов и разного деления доли нет.")),
        };
    }

    /// <summary>"41 new bars of 106, the rest repeats; no hand jumps anywhere. The work is in two places, both in the right hand."</summary>
    private static string Less(WorkPlace[] main, WorkPlace[] smaller, bool jumps, (int Fresh, int Bars) repeats, Words w)
    {
        string said = w.T($"{NewOf(repeats, w)}, the rest repeats", $"{NewOf(repeats, w)}, остальное — повторы")
            + (jumps ? "" : w.T("; no hand jumps anywhere", "; рука нигде не прыгает")) + ".";
        if (main.Length > 0)
        {
            Hand? one = OneHand(main);
            string hand = one is { } h ? w.T($", {(main.Length switch { 1 => "in", 2 => "both in", _ => "all in" })} the {HandName(h, w)}", h == Hand.Left ? " левой руки" : " правой руки") : "";
            return said + " " + w.T($"The work is in {Number(main.Length, w)} {(main.Length == 1 ? "place" : "places")}{hand}.", $"Работа — в {Number(main.Length, w)} {(main.Length == 1 ? "месте" : "местах")}{hand}.");
        }

        return smaller.Length == 0 ? said
            : said + " " + w.T($"No big work places; {w.Count(smaller.Length, "smaller one", "smaller ones", "", "", "")}.", $"Крупных мест работы нет, поменьше — {smaller.Length}.");
    }

    /// <summary>"the left hand jumps in the middle of section C."; «левая рука прыгает в середине раздела C.»; in its bars without a form.</summary>
    private static string One(WorkPlace place, IReadOnlyList<DnaSection> form, Words w)
    {
        if (place.Lead[0].Kind == WorkKind.CrossRhythm)
        {
            return w.T($"the hands divide the beat differently {In(place, form, w)}.", $"руки делят долю по-разному {In(place, form, w)}.");
        }

        bool both = place.Hands.Count > 1;
        string who = both ? w.T("both hands", "обе руки") : w.T($"the {HandName(place.Hands[0], w)}", HandName(place.Hands[0], w));
        string does = place.Lead[0].Kind switch
        {
            WorkKind.Leaps => both ? w.T("jump", "прыгают") : w.T("jumps", "прыгает"),
            WorkKind.Fast => both ? w.T("play fast notes", "играют быстрые ноты") : w.T("plays fast notes", "играет быстрые ноты"),
            WorkKind.Dense => both ? w.T("play dense chords", "играют плотные аккорды") : w.T("plays dense chords", "играет плотные аккорды"),
            _ => both ? w.T("travel far", "уходят далеко") : w.T("travels far", "уходит далеко"),
        };
        return $"{who} {does} {In(place, form, w)}.";
    }

    /// <summary>"in the middle of section B" (<see cref="FormPlaces.In"/>); "in bars 31–37" without a form.</summary>
    private static string In(WorkPlace place, IReadOnlyList<DnaSection> form, Words w) =>
        FormPlaces.In(form, place.Span, w) is { Length: > 0 } where ? where : w.InBars(place.FirstBar, place.LastBar);

    /// <summary>"in the middle of section B and at the end of section C", the list cut after a few.</summary>
    private static string Named(WorkPlace[] places, IReadOnlyList<DnaSection> form, Words w)
    {
        string[] named = [.. places.Select(place => In(place, form, w))];
        return named.Length > MostSmallerNamed ? w.Listed(named, MostSmallerNamed, "; ", " ") : w.Joined(named);
    }

    /// <summary>", both in the right hand"; «, оба — правой рукой»: where every main place is one hand's.</summary>
    private static string AllIn(WorkPlace[] main, Words w) => OneHand(main) is { } hand
        ? w.T($", {(main.Length == 2 ? "both" : "all")} in the {HandName(hand, w)}", $", {(main.Length == 2 ? "оба" : "все")} — {(hand == Hand.Left ? "левой" : "правой")} рукой")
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
            : $"{w.T($"the {HandName(first.Hand, w)}", first.Hand == Hand.Left ? "левая" : "правая")} {first.Kind switch { WorkKind.Fast => Run(lead, w), WorkKind.Dense => Dense(lead, w), _ => Travel(lead, w) }}";
        return place.Hands.Count > 1 ? w.T($"both hands: {what}", $"обе руки: {what}") : what;
    }

    /// <summary>"plays dense chords, the widest an octave and a major 3rd"; «играет плотные аккорды, самый широкий — октава и большая терция».</summary>
    private static string Dense(IReadOnlyList<WorkEvent> lead, Words w)
    {
        int widest = lead.Max(static e => e.Size);
        return widest >= WorkPlaces.DenseSemitones
            ? w.T($"plays dense chords, the widest {w.IntervalName(widest)}", $"играет плотные аккорды, самый широкий — {w.IntervalName(widest)}")
            : w.T($"plays chords of {WorkPlaces.DenseNotes} notes or more", $"играет аккорды от {WorkPlaces.DenseNotes} нот");
    }

    /// <summary>"the hands divide the beat differently — three against two, the threes in the right hand"; «руки делят долю по-разному — три против двух, триоли в правой».</summary>
    private static string Cross(WorkEvent cross, Words w)
    {
        string against = cross.Against == 4 ? w.T("four", "четырёх") : w.T("two", "двух");
        string hand = cross.Hand == Hand.Left ? w.T("left", "левой") : w.T("right", "правой");
        return w.T($"the hands divide the beat differently — three against {against}, the threes in the {hand} hand", $"руки делят долю по-разному — три против {against}, триоли в {hand}");
    }

    /// <summary>"runs in thirty-second-notes down and back, about 10 notes a second"; «бежит тридцать вторыми вниз и обратно, около 10 нот в секунду».</summary>
    private static string Run(IReadOnlyList<WorkEvent> lead, Words w)
    {
        long step = lead.GroupBy(static e => e.Step).OrderByDescending(static group => group.Count()).ThenBy(static group => group.Key).First().Key;
        string value = MotifAnalyzer.InValues(step, w) is { } named ? " " + named : "";
        string shape = WorkPlaces.ShapeOf([.. lead.SelectMany(static e => e.Line)]) switch
        {
            WorkShape.Still => w.T("within one position", "в одной позиции"),
            WorkShape.Up => w.T("up", "вверх"),
            WorkShape.Down => w.T("down", "вниз"),
            WorkShape.UpAndBack => w.T("up and back", "вверх и обратно"),
            _ => w.T("down and back", "вниз и обратно"),
        };
        int rate = lead.Max(static e => e.Size);
        return w.T($"runs{value} {shape}, about {rate} notes a second", $"бежит{value} {shape}, около {rate} {Words.RussianForm(rate, "ноты", "нот", "нот")} в секунду");
    }

    /// <summary>"climbs 3 octaves and a perfect 5th"; «поднимается на 3 октавы и чистую квинту», «опускается на 2 октавы и возвращается».</summary>
    private static string Travel(IReadOnlyList<WorkEvent> lead, Words w)
    {
        string span = w.IntervalBy(lead.Max(static e => e.High) - lead.Min(static e => e.Low));
        return WorkPlaces.ShapeOf([.. lead.SelectMany(static e => e.Line)]) switch
        {
            WorkShape.Down => w.T($"falls {span}", $"опускается на {span}"),
            WorkShape.UpAndBack => w.T($"climbs {span} and comes back", $"поднимается на {span} и возвращается"),
            WorkShape.DownAndBack => w.T($"falls {span} and comes back", $"опускается на {span} и возвращается"),
            _ => w.T($"climbs {span}", $"поднимается на {span}"),
        };
    }

    /// <summary>"start of B: right, 2 jumps · bar 23"; «начало B: правая, 2 прыжка · такт 23»; «такт 23 · правая, 2 прыжка» without a form.</summary>
    private static string Short(WorkPlace place, IReadOnlyList<DnaSection> form, Words w)
    {
        IReadOnlyList<WorkEvent> lead = place.Lead;
        string hand = place.Hands.Count > 1 ? w.T("both", "обе")
            : place.Hands[0] == Hand.Left ? w.T("left", "левая") : w.T("right", "правая");
        string what = lead[0].Kind switch
        {
            WorkKind.Leaps => w.Count(lead.Sum(static e => e.Count), "jump", "jumps", "прыжок", "прыжка", "прыжков"),
            WorkKind.Fast => w.T("fast notes", "быстрые ноты"),
            WorkKind.Dense => w.T("dense chords", "плотные аккорды"),
            WorkKind.CrossRhythm => w.T("three against " + (lead[0].Against == 4 ? "four" : "two"), "три против " + (lead[0].Against == 4 ? "четырёх" : "двух")),
            _ => w.T("travel of ", "перемещение на ") + w.IntervalBy(lead.Max(static e => e.High) - lead.Min(static e => e.Low)),
        };
        string bars = w.Bars(place.FirstBar, place.LastBar);
        return FormPlaces.Short(form, place.Span, w) is { Length: > 0 } where ? $"{where}: {hand}, {what} · {bars}" : $"{bars} · {hand}, {what}";
    }

    private static IEnumerable<string> CaveatsOf(WorkPlace[] places, bool heard, Words w)
    {
        if (places.Any(static place => place.Inferred))
        {
            yield return w.T("The hands were worked out by the app: check them.", "Руки определены приложением, проверьте.");
        }

        if (heard)
        {
            yield return w.T("The notes were heard in a recording, so repeats are not counted here.", "Ноты услышаны в записи: повторы здесь не считаем.");
        }
    }

    private static string BasisOf(bool heard, Words w)
    {
        string counted = Counted(w);
        string repeats = heard
            ? w.T("Repeats are not counted: a played repeat never matches exactly.", "Повторы не считаем: сыгранный повтор не совпадает точно.")
            : w.T("Repeats are counted bar by bar, by the top line.", "Повторы считаем по тактам, по верхнему голосу.");
        return w.T(
            $"Counted: {counted}. A place is numbered with {WorkPlaces.MainCount} jumps or bars or more, or two kinds. {repeats} Not judged: stretches, voices, pedal, fingering.",
            $"Считаем {counted}. Место получает номер, если в нём {WorkPlaces.MainCount} прыжка или такта и больше или два вида. {repeats} Не оцениваем растяжки, полифонию, педаль и аппликатуру.");
    }

    /// <summary>What the places of work count, with the thresholds: the strip's «Как посчитано» and the selection's «Где трудно».</summary>
    private static string Counted(Words w) => w.T(
        $"hand jumps of an octave or more within a beat, runs of {WorkPlaces.RunOnsets} notes or more in one hand at {WorkPlaces.FastPerSecond} notes a second or faster at the piece's tempo, bars where a hand covers more than an octave and a half in {WorkPlaces.TravelOnsets} onsets or more, chords of {WorkPlaces.DenseNotes} notes or more or wider than an octave in one hand on {WorkPlaces.DenseOnsets} onsets or more, and beats the hands divide differently, three against two or four, on {WorkPlaces.CrossBeats} beats or more",
        $"прыжки руки на октаву и больше быстрее доли, места, где одна рука играет {WorkPlaces.RunOnsets} нот подряд и больше со скоростью от {WorkPlaces.FastPerSecond} нот в секунду в темпе пьесы, такты, где рука проходит больше полутора октав за {WorkPlaces.TravelOnsets} атак и больше, аккорды одной руки от {WorkPlaces.DenseNotes} нот или шире октавы на {WorkPlaces.DenseOnsets} атаках и больше и доли, которые руки делят по-разному (три против двух или четырёх), на {WorkPlaces.CrossBeats} долях и больше");

    /// <summary>
    /// "Work: middle of B (31–37), end of C (79–81) · 41 new bars of 106"; «Работа: середина B (31–37), конец C (79–81) · новых
    /// тактов 41 из 106»; «Работа: такты 31–37, 79–81 · …» without a form.
    /// </summary>
    private static string MemoOf(WorkPlace[] main, IReadOnlyList<DnaSection> form, (int Fresh, int Bars)? repeats, Words w)
    {
        var parts = new List<string>();
        if (main.Length > 0)
        {
            parts.Add(w.T("Work: ", "Работа: ") + (form.Count > 0
                ? string.Join(", ", main.Select(place => $"{FormPlaces.Short(form, place.Span, w)} ({Words.Range(place.FirstBar, place.LastBar)})"))
                : w.Bars(string.Join(", ", Ranges(main)), main.Length == 1 && main[0].FirstBar == main[0].LastBar)));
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
        w.T(
            $"{repeats.Fresh} new {(repeats.Fresh == 1 ? "bar" : "bars")} of {repeats.Bars}",
            $"{repeats.Fresh} {Words.RussianForm(repeats.Fresh, "новый такт", "новых такта", "новых тактов")} из {repeats.Bars}");

    private static string SmallerWhere(WorkPlace[] smaller, IReadOnlyList<DnaSection> form, Words w) =>
        form.Count > 0 ? Named(smaller, form, w) : w.Bars(Listed(smaller, w), smaller.Length == 1);

    private static string[] Ranges(IEnumerable<WorkPlace> places) => [.. places.Select(static place => Words.Range(place.FirstBar, place.LastBar))];

    private static string Listed(WorkPlace[] places, Words w) => w.Listed(Ranges(places), MostSmallerNamed, ", ", " ");

    /// <summary>The hand every place is measured in alone, when they share one.</summary>
    private static Hand? OneHand(WorkPlace[] places) =>
        places.SelectMany(static place => place.Hands).Distinct().ToArray() is [var hand] ? hand : null;

    private static string HandName(Hand hand, Words w) => hand == Hand.Left ? w.T("left hand", "левая рука") : w.T("right hand", "правая рука");

    /// <summary>"one", "two", "three"; «одном», «двух», «трёх» (after «в»).</summary>
    private static string Number(int count, Words w) => count switch
    {
        1 => w.T("one", "одном"),
        2 => w.T("two", "двух"),
        _ => w.T("three", "трёх"),
    };
}