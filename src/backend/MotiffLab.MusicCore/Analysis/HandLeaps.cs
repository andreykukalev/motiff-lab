using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// A place where one hand jumps (<see cref="HandLeaps"/>): the hand, its bars, how many jumps and the widest, whether the
/// hands are the app's guess, and the notes of every jump in time order, then by pitch.
/// </summary>
/// <param name="Largest">The widest jump in semitones: how far the hand's middle moves, a half rounded up.</param>
/// <param name="Inferred">Some note's hand is the app's guess (<see cref="StaffHands.IsInferred"/>), not the file's or the player's.</param>
/// <param name="Span">From the first jump's first onset to the end of the last one's notes.</param>
public sealed record LeapPlace(Hand Hand, int FirstBar, int LastBar, int Count, int Largest, bool Inferred, TickSpan Span, IReadOnlyList<string> NoteIds)
{
    /// <summary>
    /// "left hand, bars 23–26: 4 jumps, the widest an octave and a minor 6th"; "левая рука, такты 23–26: 4 прыжка, самый
    /// большой — на октаву и малую сексту": in a sentence, capitalised where it stands alone.
    /// </summary>
    public string Text { get; init; } = "";

    public bool Equals(LeapPlace? other) =>
        other is not null && (Hand, FirstBar, LastBar, Count, Largest, Inferred, Span, Text) == (other.Hand, other.FirstBar, other.LastBar, other.Count, other.Largest, other.Inferred, other.Span, other.Text)
        && NoteIds.SequenceEqual(other.NoteIds, StringComparer.Ordinal);

    public override int GetHashCode() => HashCode.Combine(Hand, FirstBar, LastBar, Count, Largest, Span);
}

/// <summary>
/// Where a hand jumps (v1.15, Andrei 2026-12-07 19:36Z: in a passage the hand stays in one position or moves by passing
/// fingers, but sometimes it has to jump, and that is hard). Within one hand, from one onset to the next (a note or a
/// chord; the hand's position is its lowest to its highest key), the hand jumps when its middle moves an octave or more,
/// the two positions do not lie within one octave together, and the next onset comes within a beat (the written beat,
/// as the density lane counts it). So an octave passage by step, a broken chord or an Alberti bass within an octave and an
/// octave struck in turn stay under the palm; a stride bass, the low note then the chord above it, jumps; a jump with a
/// bar to make it does not. The hands are the ones the staves show (<see cref="StaffHands"/>), the app's guess where the
/// file gives none, and say so. One rule for the map's «Где рука прыгает» and the selection's fact <c>character.leaps</c>.
/// Pure.
/// </summary>
internal static class HandLeaps
{
    /// <summary>What lies under the palm: an octave.</summary>
    public const int Reach = 12;

    /// <summary>The most places the map names, the most jumps first.</summary>
    public const int MaxPlaces = 5;

    /// <summary>A jump within this many bars after a place's last bar joins it: one bar without a jump between.</summary>
    private const int JoinBars = 2;

    /// <summary>The fact's id in the character lens.</summary>
    public const string FactId = "character.leaps";

    /// <summary>One jump: the hand, the notes struck it leaves and lands on, and how far its middle moves.</summary>
    private sealed record Leap(Hand Hand, Note[] From, Note[] To, int Semitones);

    /// <summary>
    /// The places where <paramref name="notes"/> make a hand jump, in time order, each hand's jumps joined while they come
    /// within <see cref="JoinBars"/> bars of each other. <paramref name="hands"/> holds each note's hand by id (a note
    /// without one is left out).
    /// </summary>
    public static IReadOnlyList<LeapPlace> Places(IReadOnlyList<Note> notes, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, Words words)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(hands);
        ArgumentNullException.ThrowIfNull(meter);
        var places = new List<LeapPlace>();
        foreach (Hand hand in new[] { Hand.Left, Hand.Right })
        {
            List<Leap> run = [];
            foreach (Leap leap in Leaps(notes.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand), hand, meter))
            {
                if (run.Count > 0 && meter.BarAt(leap.From[0].Span.Onset).Number > meter.BarAt(run[^1].To[0].Span.Onset).Number + JoinBars)
                {
                    places.Add(Place(run, meter, words));
                    run = [];
                }

                run.Add(leap);
            }

            if (run.Count > 0)
            {
                places.Add(Place(run, meter, words));
            }
        }

        return [.. places.OrderBy(static place => place.Span.Onset).ThenBy(static place => place.Hand)];
    }

    /// <summary>The places the map names: the most jumps first, then the widest, then the earliest; at most <see cref="MaxPlaces"/>.</summary>
    public static IReadOnlyList<LeapPlace> Main(IReadOnlyList<LeapPlace> places) =>
        [.. places.OrderByDescending(static place => place.Count).ThenByDescending(static place => place.Largest).ThenBy(static place => place.Span.Onset).Take(MaxPlaces)];

    /// <summary>
    /// The selection's fact (lens Character) naming where the hand jumps in <paramref name="chosen"/>, each place a place of
    /// the fact; null where no hand jumps there. Detected when every note's hand is the file's or the player's, else inferred.
    /// </summary>
    public static MotifFact? Fact(IReadOnlyList<Note> chosen, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, Words w)
    {
        IReadOnlyList<LeapPlace> places = Places(chosen, hands, meter, w);
        if (places.Count == 0)
        {
            return null;
        }

        bool inferred = places.Any(static place => place.Inferred);
        string said = string.Join("; ", places.Select(static place => place.Text));
        string basis = w.T(
            "Measured hand by hand from each onset to the next, a note or a chord taken from its lowest key to its highest: a jump where the hand's middle moves an octave or more, the two do not lie within one octave, and the next onset comes within a beat.",
            "Измерено по каждой руке от атаки к следующей, нота или аккорд — от нижней клавиши до верхней: прыжок там, где середина руки сдвигается на октаву и больше, обе позиции не укладываются в одну октаву, а следующая атака приходит не позже чем через долю.");
        return new MotifFact(
            FactId,
            FactLens.Character,
            inferred ? FactCertainty.Inferred : FactCertainty.Detected,
            w.T($"Hand jumps, an octave or more within a beat: {said}.", $"Прыжки руки на октаву и больше быстрее доли: {said}."),
            inferred ? $"{basis} {w.T("The hands were worked out by the app: check them.", "Руки определены приложением, проверьте.")}" : basis)
        {
            Brief = Words.Capitalize(said) + ".",
            Places = [.. places.Select(static place => new FactPlace(place.Text, place.Span, place.NoteIds))],
        };
    }

    /// <summary>Each jump of one hand's <paramref name="notes"/>, in time order.</summary>
    private static IEnumerable<Leap> Leaps(IEnumerable<Note> notes, Hand hand, MeterMap meter)
    {
        Note[][] struck = Struck(notes);
        for (int i = 1; i < struck.Length; i++)
        {
            Note[] from = struck[i - 1];
            Note[] to = struck[i];
            long beat = meter.BarAt(from[0].Span.Onset).Signature.BeatTicks;
            if (to[0].Span.Onset.Value - from[0].Span.Onset.Value <= beat && Jump(from, to) is { } semitones)
            {
                yield return new Leap(hand, from, to, semitones);
            }
        }
    }

    /// <summary>
    /// How far the hand moves from one position to the next, in semitones (its middle's move, a half rounded up), when it
    /// jumps; null when the next lies under the palm: within one octave of the first together, or its middle less than an
    /// octave away.
    /// </summary>
    private static int? Jump(Note[] from, Note[] to)
    {
        (int low, int high) a = (from.Min(static note => note.Pitch.MidiNumber), from.Max(static note => note.Pitch.MidiNumber));
        (int low, int high) b = (to.Min(static note => note.Pitch.MidiNumber), to.Max(static note => note.Pitch.MidiNumber));
        int together = Math.Max(a.high, b.high) - Math.Min(a.low, b.low);
        int twice = Math.Abs(b.low + b.high - a.low - a.high);
        return together > Reach && twice >= 2 * Reach ? (twice + 1) / 2 : null;
    }

    /// <summary>The notes struck together (within <see cref="HandInference.ChordWindow"/> of the first), by onset.</summary>
    private static Note[][] Struck(IEnumerable<Note> notes)
    {
        var groups = new List<Note[]>();
        var group = new List<Note>();
        foreach (Note note in notes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal))
        {
            if (group.Count > 0 && note.Span.Onset.Value - group[0].Span.Onset.Value > HandInference.ChordWindow)
            {
                groups.Add([.. group]);
                group.Clear();
            }

            group.Add(note);
        }

        if (group.Count > 0)
        {
            groups.Add([.. group]);
        }

        return [.. groups];
    }

    /// <summary>A run of one hand's jumps as a place, with its words.</summary>
    private static LeapPlace Place(List<Leap> run, MeterMap meter, Words w)
    {
        Note[] notes = [.. run.SelectMany(static leap => leap.From.Concat(leap.To)).DistinctBy(static note => note.Id)
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        int first = meter.BarAt(run[0].From[0].Span.Onset).Number;
        int last = meter.BarAt(run[^1].To[0].Span.Onset).Number;
        int largest = run.Max(static leap => leap.Semitones);
        Hand hand = run[0].Hand;
        var place = new LeapPlace(hand, first, last, run.Count, largest, notes.Any(StaffHands.IsInferred), TickSpan.FromBounds(notes[0].Span.Onset, notes.Max(static note => note.Span.End)), [.. notes.Select(static note => note.Id)]);
        string who = hand == Hand.Left ? w.T("left hand", "левая рука") : w.T("right hand", "правая рука");
        string what = run.Count == 1
            ? w.T($"a jump of {w.IntervalBy(largest)}", $"прыжок на {w.IntervalBy(largest)}")
            : w.T(
                $"{run.Count} jumps, the widest {w.IntervalBy(largest)}",
                $"{w.Count(run.Count, "", "", "прыжок", "прыжка", "прыжков")}, самый большой — на {w.IntervalBy(largest)}");
        return place with { Text = $"{who}, {w.Bars(Words.Range(first, last), first == last)}: {what}" };
    }
}