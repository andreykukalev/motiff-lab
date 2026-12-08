using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What makes a place of work on the map: a hand jumping, a fast run, a hand travelling far within a bar.</summary>
public enum WorkKind
{
    /// <summary>A hand jumps an octave or more within a beat (<see cref="HandLeaps"/>).</summary>
    Leaps,

    /// <summary>One hand plays a run of notes faster than <see cref="WorkPlaces.FastPerSecond"/> a second.</summary>
    Fast,

    /// <summary>One hand covers more than an octave and a half within a bar while its fingers pass.</summary>
    Travel,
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
/// <param name="Count">What it counts in the place: jumps for leaps, bars for a fast run or a hand's travel.</param>
/// <param name="Size">The widest jump in semitones; notes a second for a fast run, rounded; the span in semitones for a travel.</param>
/// <param name="Low">The lowest note it holds (MIDI), for a travel's span over several bars.</param>
/// <param name="High">The highest note it holds (MIDI).</param>
public sealed record WorkEvent(WorkKind Kind, Hand Hand, int FirstBar, int LastBar, int Count, int Size, int Low, int High, TickSpan Span, IReadOnlyList<string> NoteIds)
{
    /// <summary>The hand's outer line, a note per onset in time order: the highest for the right hand, the lowest for the left.</summary>
    public IReadOnlyList<int> Line { get; init; } = [];

    /// <summary>Ticks between a run's onsets, the most frequent (the shorter on a tie); 0 for a jump or a travel.</summary>
    public long Step { get; init; }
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

    /// <summary>
    /// The places of work of <paramref name="notes"/> in time order, the main ones numbered, at <paramref name="tempoTenths"/>
    /// (the piece's usual tempo, tenths of a quarter a minute, <see cref="TempoProfile.Usual"/>). Their words are
    /// <see cref="PieceWork"/>'s.
    /// </summary>
    public static IReadOnlyList<WorkPlace> Of(IReadOnlyList<Note> notes, MeterMap meter, int tempoTenths, Words words)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        var events = new List<WorkEvent>();
        events.AddRange(HandLeaps.Places(notes, hands, meter, words).Select(static place =>
            new WorkEvent(WorkKind.Leaps, place.Hand, place.FirstBar, place.LastBar, place.Count, place.Largest, 0, 0, place.Span, place.NoteIds)));
        foreach (Hand hand in new[] { Hand.Left, Hand.Right })
        {
            Note[][] struck = HandLeaps.Struck(notes.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand));
            events.AddRange(Runs(struck, hand, meter, tempoTenths));
            events.AddRange(Travels(struck, hand, meter));
        }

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