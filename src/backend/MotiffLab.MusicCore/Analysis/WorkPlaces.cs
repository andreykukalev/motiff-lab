using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// What makes a place of work on the map and in the selection: a hand jumping, a fast run, a hand travelling far within a bar,
/// dense chords, the hands dividing a beat differently (v1.16).
/// </summary>
public enum WorkKind
{
    /// <summary>A hand jumps an octave or more within a beat (<see cref="HandLeaps"/>).</summary>
    Leaps,

    /// <summary>One hand plays a run of notes faster than <see cref="WorkPlaces.FastPerSecond"/> a second.</summary>
    Fast,

    /// <summary>One hand covers more than an octave and a half within a bar while its fingers pass.</summary>
    Travel,

    /// <summary>One hand strikes <see cref="WorkPlaces.DenseNotes"/> notes at once or a chord wider than an octave, on <see cref="WorkPlaces.DenseOnsets"/> onsets or more (v1.16).</summary>
    Dense,

    /// <summary>The hands divide the same beat differently, three against two or four, on <see cref="WorkPlaces.CrossBeats"/> beats or more (v1.16).</summary>
    CrossRhythm,
}

/// <summary>Which way a hand's line goes over a run or a travel (v1.15: «бежит вниз и обратно», «поднимается на …»).</summary>
public enum WorkShape
{
    /// <summary>Within a whole tone: it stays in one position.</summary>
    Still,

    /// <summary>It ends half its range or more above where it starts, near its top.</summary>
    Up,

    /// <summary>It ends half its range or more below where it starts, near its bottom.</summary>
    Down,

    /// <summary>It goes up further than down and comes back to near where it started.</summary>
    UpAndBack,

    /// <summary>It goes down further than up and comes back to near where it started.</summary>
    DownAndBack,
}

/// <summary>One thing measured in a place of work: its kind, hand and bars, and its numbers.</summary>
/// <param name="Count">What it counts in the place: jumps for leaps, bars for a fast run, a hand's travel, dense chords or a cross rhythm.</param>
/// <param name="Size">The widest jump in semitones; notes a second for a fast run, rounded; the span in semitones for a travel or the widest dense chord; the beats crossed for a cross rhythm.</param>
/// <param name="Low">The lowest note it holds (MIDI), for a travel's span over several bars.</param>
/// <param name="High">The highest note it holds (MIDI).</param>
public sealed record WorkEvent(WorkKind Kind, Hand Hand, int FirstBar, int LastBar, int Count, int Size, int Low, int High, TickSpan Span, IReadOnlyList<string> NoteIds)
{
    /// <summary>The hand's outer line, a note per onset in time order: the highest for the right hand, the lowest for the left.</summary>
    public IReadOnlyList<int> Line { get; init; } = [];

    /// <summary>Ticks between a run's onsets, the most frequent (the shorter on a tie); 0 for a jump or a travel.</summary>
    public long Step { get; init; }

    /// <summary>For a cross rhythm, what the other hand divides the beat into against the threes: 2 or 4; 0 otherwise.</summary>
    public int Against { get; init; }
}

/// <summary>
/// A place of work: the bars where jumps, fast runs and a hand's travel come together (<see cref="WorkPlaces"/>), its number
/// on the map's strip when it is one of the main ones, and its words (<see cref="PieceWork"/>).
/// </summary>
/// <param name="Number">1 to <see cref="WorkPlaces.MostMain"/> for a main place, in time order; 0 for a smaller one.</param>
/// <param name="Inferred">Some note's hand is the app's guess (<see cref="StaffHands.IsInferred"/>): the strip draws it dashed.</param>
public sealed record WorkPlace(int FirstBar, int LastBar, TickSpan Span, IReadOnlyList<WorkEvent> Events, int Number, bool Inferred, IReadOnlyList<string> NoteIds)
{
    /// <summary>"Bars 31–37"; "Такты 31–37".</summary>
    public string Bars { get; init; } = "";

    /// <summary>Where it sits in the form (<see cref="FormPlaces"/>): "Middle of section B"; «Середина раздела B»; empty without a form.</summary>
    public string Place { get; init; } = "";

    /// <summary>What happens there: "the right hand runs in thirty-second-notes down and back, about 10 notes a second"; «правая бежит тридцать вторыми вниз и обратно, около 10 нот в секунду».</summary>
    public string What { get; init; } = "";

    /// <summary>"start of B: right, 2 jumps · bar 23"; «начало B: правая, 2 прыжка · такт 23»: the place in the line of smaller ones, by its bars alone without a form.</summary>
    public string Short { get; init; } = "";

    /// <summary>"The notes in bar 5 are still to check." where it holds recognised notes still to check (<see cref="NoteDoubt"/>); null otherwise.</summary>
    public string? Doubt { get; init; }

    /// <summary>One of the main places, numbered on the strip.</summary>
    public bool Main => Number > 0;

    /// <summary>The hands it is measured in, left first.</summary>
    public IReadOnlyList<Hand> Hands => [.. Events.Select(static e => e.Hand).Distinct().Order()];

    /// <summary>Its kinds, in <see cref="WorkKind"/>'s order.</summary>
    public IReadOnlyList<WorkKind> Kinds => [.. Events.Select(static e => e.Kind).Distinct().Order()];

    /// <summary>All it counts: its jumps and the bars of its runs and travels.</summary>
    public int Count => Events.Sum(static e => e.Count);

    /// <summary>
    /// What the place's words name: of its kinds in each hand, the one that counts most, a jump before a run before a
    /// travel when they count as much, the left hand first. Its events in time order.
    /// </summary>
    public IReadOnlyList<WorkEvent> Lead =>
        [.. Events.GroupBy(static e => (e.Kind, e.Hand))
            .OrderByDescending(static group => group.Sum(static e => e.Count)).ThenBy(static group => group.Key.Kind).ThenBy(static group => group.Key.Hand)
            .First()];
}

/// <summary>
/// Where the work in a piece is (v1.15 «Полоса работы», Andrei 2026-12-07 19:39Z: some pieces sound hard and are simple,
/// others seem trivial and hide one place where you get stuck; the lead chose the designer's variant 3). Three things are
/// measured in each hand, as the staves show the hands (<see cref="StaffHands"/>): where it jumps (<see cref="HandLeaps"/>),
/// where it plays a fast run, and where it travels far within a bar. They join into places while they come within
/// <see cref="HandLeaps.JoinBars"/> bars of each other, in either hand; a place is main where it counts
/// <see cref="MainCount"/> or more or holds two kinds, at most <see cref="MostMain"/>, the most kinds and then the most
/// counted first. The thresholds are the lead's (2026-12-07, after the designer's prototype over Für Elise and four other
/// pieces), to be tuned after Andrei's test. Stretches, chords, voices, pedal and fingering are not judged. Pure.
/// </summary>
internal static class WorkPlaces
{
    /// <summary>Notes a second from which a run is fast: Für Elise's 32nds at ♩ = 72 (9.6 a second) are, its 16ths (4.8) are not.</summary>
    public const int FastPerSecond = 8;

    /// <summary>Onsets in a row that make a run: fewer is a turn or a grace, not a passage to practise.</summary>
    public const int RunOnsets = 6;

    /// <summary>Semitones one hand covers within a bar that make it travel: more than an octave and a half, beyond one position.</summary>
    public const int TravelSemitones = 19;

    /// <summary>Onsets in that bar that make the travel the fingers' (passing), not a chord held or a single jump (which leaps count).</summary>
    public const int TravelOnsets = 6;

    /// <summary>What a place counts to be main: three jumps or bars of runs or travel; one or two is a smaller place, a dot.</summary>
    public const int MainCount = 3;

    /// <summary>The most main places the strip numbers: more would say nothing about where the work is.</summary>
    public const int MostMain = 3;

    /// <summary>Notes one hand strikes at once that make a chord dense (lead decision 5 of 1.16).</summary>
    public const int DenseNotes = 4;

    /// <summary>Semitones from a chord's lowest note to its highest, in one hand, that make it dense: wider than an octave.</summary>
    public const int DenseSemitones = 13;

    /// <summary>Dense onsets of one hand, each within <see cref="HandLeaps.JoinBars"/> bars of the one before, that make a place.</summary>
    public const int DenseOnsets = 3;

    /// <summary>Beats the hands divide differently, each within <see cref="HandLeaps.JoinBars"/> bars of the one before, that make a place.</summary>
    public const int CrossBeats = 2;

    /// <summary>
    /// The places of work of <paramref name="notes"/> in time order, the main ones numbered, at <paramref name="tempoTenths"/>
    /// (the piece's usual tempo, tenths of a quarter a minute, <see cref="TempoProfile.Usual"/>). Their words are
    /// <see cref="PieceWork"/>'s.
    /// </summary>
    /// <param name="hands">Each note's hand by id as the whole piece's staves show it, for a selection's notes; read from <paramref name="notes"/> when null.</param>
    public static IReadOnlyList<WorkPlace> Of(IReadOnlyList<Note> notes, MeterMap meter, int tempoTenths, IReadOnlyDictionary<string, Hand>? hands = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        hands ??= StaffHands.Of(notes);
        var events = new List<WorkEvent>();
        events.AddRange(HandLeaps.Places(notes, hands, meter).Select(static place =>
            new WorkEvent(WorkKind.Leaps, place.Hand, place.FirstBar, place.LastBar, place.Count, place.Largest, 0, 0, place.Span, place.NoteIds)));
        var struckBy = new Dictionary<Hand, Note[][]>();
        foreach (Hand hand in new[] { Hand.Left, Hand.Right })
        {
            Note[][] struck = HandLeaps.Struck(notes.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand));
            struckBy[hand] = struck;
            events.AddRange(Runs(struck, hand, meter, tempoTenths));
            events.AddRange(Travels(struck, hand, meter));
            events.AddRange(Dense(struck, hand, meter));
        }

        events.AddRange(CrossRhythm(struckBy[Hand.Right], struckBy[Hand.Left], meter));

        Dictionary<string, Note> byId = notes.ToDictionary(static note => note.Id, StringComparer.Ordinal);
        List<WorkPlace> places = Joined(events, byId);
        HashSet<WorkPlace> main = [.. places.Where(static place => place.Count >= MainCount || place.Kinds.Count > 1)
            .OrderByDescending(static place => place.Kinds.Count).ThenByDescending(static place => place.Count).ThenBy(static place => place.Span.Onset)
            .Take(MostMain)];
        int number = 0;
        return [.. places.Select(place => main.Contains(place) ? place with { Number = ++number } : place)];
    }

    /// <summary>
    /// The fast runs of one hand's struck onsets: <see cref="RunOnsets"/> or more in a row, each following the one before at
    /// <see cref="FastPerSecond"/> a second or faster. A chord counts once.
    /// </summary>
    private static IEnumerable<WorkEvent> Runs(Note[][] struck, Hand hand, MeterMap meter, int tempoTenths)
    {
        for (int first = 0; first < struck.Length;)
        {
            int last = first;
            while (last + 1 < struck.Length && Fast(struck[last + 1][0].Span.Onset.Value - struck[last][0].Span.Onset.Value, tempoTenths))
            {
                last++;
            }

            if (last - first + 1 >= RunOnsets)
            {
                Note[][] run = struck[first..(last + 1)];
                long length = struck[last][0].Span.Onset.Value - struck[first][0].Span.Onset.Value;
                int firstBar = meter.BarAt(run[0][0].Span.Onset).Number;
                int lastBar = meter.BarAt(struck[last][0].Span.Onset).Number;
                yield return Event(WorkKind.Fast, hand, firstBar, lastBar, lastBar - firstBar + 1, PerSecond(last - first, length, tempoTenths), run);
            }

            first = last + 1;
        }
    }

    /// <summary>
    /// Whether onsets <paramref name="gap"/> ticks apart come at <see cref="FastPerSecond"/> a second or faster at
    /// <paramref name="tempoTenths"/>: a second holds tenths × 480 / 600 ticks, so in whole numbers 4 × tenths ≥ 5 × rate × gap.
    /// </summary>
    private static bool Fast(long gap, int tempoTenths) => 4L * tempoTenths >= 5L * FastPerSecond * gap;

    /// <summary><paramref name="steps"/> onsets after the first in <paramref name="length"/> ticks, as notes a second, rounded.</summary>
    private static int PerSecond(int steps, long length, int tempoTenths) =>
        (int)(((8L * tempoTenths * steps) + (5 * length)) / Math.Max(1, 10 * length));

    /// <summary>The bars where one hand travels: <see cref="TravelSemitones"/> or more from its lowest to its highest note, in <see cref="TravelOnsets"/> onsets or more.</summary>
    private static IEnumerable<WorkEvent> Travels(Note[][] struck, Hand hand, MeterMap meter)
    {
        foreach (IGrouping<int, Note[]> bar in struck.GroupBy(group => meter.BarAt(group[0].Span.Onset).Number))
        {
            Note[][] groups = [.. bar];
            Note[] notes = [.. groups.SelectMany(static group => group)];
            int span = notes.Max(static note => note.Pitch.MidiNumber) - notes.Min(static note => note.Pitch.MidiNumber);
            if (span >= TravelSemitones && groups.Length >= TravelOnsets)
            {
                yield return Event(WorkKind.Travel, hand, bar.Key, bar.Key, 1, span, groups);
            }
        }
    }

    /// <summary>
    /// The dense chords of one hand's struck onsets: <see cref="DenseNotes"/> notes or more at once, or wider than an octave
    /// (<see cref="DenseSemitones"/>), joined while each comes within <see cref="HandLeaps.JoinBars"/> bars of the one before;
    /// a run of <see cref="DenseOnsets"/> or more counts its bars.
    /// </summary>
    private static IEnumerable<WorkEvent> Dense(Note[][] struck, Hand hand, MeterMap meter)
    {
        Note[][] dense = [.. struck.Where(static group => group.Length >= DenseNotes || group.Max(static note => note.Pitch.MidiNumber) - group.Min(static note => note.Pitch.MidiNumber) >= DenseSemitones)];
        foreach (List<Note[]> run in Joined(dense, group => meter.BarAt(group[0].Span.Onset).Number).Where(static run => run.Count >= DenseOnsets))
        {
            int first = meter.BarAt(run[0][0].Span.Onset).Number;
            int last = meter.BarAt(run[^1][0].Span.Onset).Number;
            int widest = run.Max(static group => group.Max(static note => note.Pitch.MidiNumber) - group.Min(static note => note.Pitch.MidiNumber));
            yield return Event(WorkKind.Dense, hand, first, last, last - first + 1, widest, [.. run]);
        }
    }

    /// <summary>
    /// Where the hands divide the same felt beat (<see cref="FeltPulse"/>) differently: one strikes on a third of it and not
    /// on a quarter, the other on a quarter or a half and not on a third; <see cref="CrossBeats"/> such beats or more, joined
    /// while each comes within <see cref="HandLeaps.JoinBars"/> bars of the one before, count their bars, given to the hand that plays the threes.
    /// </summary>
    private static IEnumerable<WorkEvent> CrossRhythm(Note[][] right, Note[][] left, MeterMap meter)
    {
        var beats = new List<(int Bar, Hand Threes, Division Other, Note[][] Struck)>();
        foreach (IGrouping<long, (Note[] Group, Hand Hand)> beat in right.Select(static group => (Group: group, Hand: Hand.Right)).Concat(left.Select(static group => (Group: group, Hand: Hand.Left)))
            .GroupBy(entry => BeatOf(entry.Group[0].Span.Onset, meter)).OrderBy(static beat => beat.Key))
        {
            // A pickup's beat may start before the piece does: its bar is the bar its notes are in.
            Bar bar = meter.BarAt(beat.First().Group[0].Span.Onset);
            long length = FeltPulse.Ticks(bar.Signature);
            Division r = DivisionOf(beat.Where(static entry => entry.Hand == Hand.Right).Select(entry => entry.Group[0].Span.Onset.Value - beat.Key), length);
            Division l = DivisionOf(beat.Where(static entry => entry.Hand == Hand.Left).Select(entry => entry.Group[0].Span.Onset.Value - beat.Key), length);
            if ((r, l) is (Division.Threes, Division.Twos or Division.Fours) or (Division.Twos or Division.Fours, Division.Threes))
            {
                beats.Add((bar.Number, r == Division.Threes ? Hand.Right : Hand.Left, r == Division.Threes ? l : r, [.. beat.Select(static entry => entry.Group)]));
            }
        }

        foreach (List<(int Bar, Hand Threes, Division Other, Note[][] Struck)> run in Joined(beats, static beat => beat.Bar).Where(static run => run.Count >= CrossBeats))
        {
            int first = run[0].Bar;
            int last = run[^1].Bar;
            Hand threes = run.GroupBy(static beat => beat.Threes).OrderByDescending(static group => group.Count()).ThenBy(static group => group.Key).First().Key;
            int against = run.Any(static beat => beat.Other == Division.Fours) ? 4 : 2;
            yield return Event(WorkKind.CrossRhythm, threes, first, last, last - first + 1, run.Count, [.. run.SelectMany(static beat => beat.Struck).OrderBy(static group => group[0].Span.Onset)]) with { Against = against };
        }
    }

    private enum Division
    {
        None,
        Threes,
        Twos,
        Fours,
    }

    /// <summary>
    /// How a hand's onsets <paramref name="offsets"/> into a beat of <paramref name="length"/> ticks divide it: every one on a
    /// third, on the half, or on a quarter (one at least off the half); none where it strikes only on the beat or elsewhere.
    /// </summary>
    private static Division DivisionOf(IEnumerable<long> offsets, long length)
    {
        long[] inside = [.. offsets.Where(offset => offset > 0 && offset < length)];
        return inside.Length == 0 ? Division.None
            : inside.All(offset => 3 * offset % length == 0) ? Division.Threes
            : inside.All(offset => 2 * offset % length == 0) ? Division.Twos
            : inside.All(offset => 4 * offset % length == 0) ? Division.Fours
            : Division.None;
    }

    /// <summary>The start of the felt beat <paramref name="at"/> lies in, counted from where its bar would start in full (a pickup ends on the bar line).</summary>
    private static long BeatOf(Tick at, MeterMap meter)
    {
        Bar bar = meter.BarAt(at);
        long beat = FeltPulse.Ticks(bar.Signature);
        return bar.Origin + ((at.Value - bar.Origin) / beat * beat);
    }

    /// <summary>The items in runs, the next joining a run while its bar comes within <see cref="HandLeaps.JoinBars"/> bars of the run's last.</summary>
    private static List<List<T>> Joined<T>(IEnumerable<T> items, Func<T, int> barOf)
    {
        var runs = new List<List<T>>();
        foreach (T item in items)
        {
            if (runs.Count == 0 || barOf(item) > barOf(runs[^1][^1]) + HandLeaps.JoinBars)
            {
                runs.Add([]);
            }

            runs[^1].Add(item);
        }

        return runs;
    }

    private static WorkEvent Event(WorkKind kind, Hand hand, int firstBar, int lastBar, int count, int size, Note[][] struck)
    {
        Note[] notes = [.. struck.SelectMany(static group => group)];
        return new(kind, hand, firstBar, lastBar, count, size, notes.Min(static note => note.Pitch.MidiNumber), notes.Max(static note => note.Pitch.MidiNumber),
            TickSpan.FromBounds(notes.Min(static note => note.Span.Onset), notes.Max(static note => note.Span.End)), [.. notes.Select(static note => note.Id)])
        {
            Line = [.. struck.Select(group => hand == Hand.Left ? group.Min(static note => note.Pitch.MidiNumber) : group.Max(static note => note.Pitch.MidiNumber))],
            Step = kind == WorkKind.Fast
                ? struck.Zip(struck.Skip(1), static (a, b) => b[0].Span.Onset.Value - a[0].Span.Onset.Value)
                    .GroupBy(static gap => gap).OrderByDescending(static gap => gap.Count()).ThenBy(static gap => gap.Key).First().Key
                : 0,
        };
    }

    /// <summary>
    /// Which way <paramref name="line"/> goes: still within a whole tone; up or down where it ends half its range or more
    /// from its start and in the last quarter of its range that way; else there and back, towards the extreme further from
    /// its start.
    /// </summary>
    public static WorkShape ShapeOf(IReadOnlyList<int> line)
    {
        ArgumentNullException.ThrowIfNull(line);
        if (line.Count == 0 || line.Max() - line.Min() <= 2)
        {
            return WorkShape.Still;
        }

        (int low, int high, int first, int last) = (line.Min(), line.Max(), line[0], line[^1]);
        int range = high - low;
        return (last - first) * 2 >= range && (last - low) * 4 >= range * 3 ? WorkShape.Up
            : (first - last) * 2 >= range && (high - last) * 4 >= range * 3 ? WorkShape.Down
            : first - low > high - first ? WorkShape.DownAndBack
            : WorkShape.UpAndBack;
    }

    /// <summary>The events joined into places in time order, while the next starts within <see cref="HandLeaps.JoinBars"/> bars of a place's last.</summary>
    private static List<WorkPlace> Joined(List<WorkEvent> events, Dictionary<string, Note> notes)
    {
        var places = new List<WorkPlace>();
        var run = new List<WorkEvent>();
        foreach (WorkEvent next in events.OrderBy(static e => e.FirstBar).ThenBy(static e => e.LastBar).ThenBy(static e => e.Kind).ThenBy(static e => e.Hand))
        {
            if (run.Count > 0 && next.FirstBar > run.Max(static e => e.LastBar) + HandLeaps.JoinBars)
            {
                places.Add(Place(run, notes));
                run = [];
            }

            run.Add(next);
        }

        if (run.Count > 0)
        {
            places.Add(Place(run, notes));
        }

        return places;
    }

    private static WorkPlace Place(List<WorkEvent> events, Dictionary<string, Note> notes)
    {
        string[] ids = [.. events.SelectMany(static e => e.NoteIds).Distinct(StringComparer.Ordinal)];
        TickSpan span = TickSpan.FromBounds(events.Min(static e => e.Span.Onset), events.Max(static e => e.Span.End));
        return new WorkPlace(events.Min(static e => e.FirstBar), events.Max(static e => e.LastBar), span, [.. events], 0, ids.Any(id => StaffHands.IsInferred(notes[id])), ids);
    }
}