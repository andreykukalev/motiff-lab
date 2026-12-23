using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A place where the piece stops: the melody note it arrives at, and whether it is at home (full) or on tension (half).</summary>
/// <param name="Arrival">The note the melody arrives at; the stop is where it starts, to the tick.</param>
/// <param name="GoesOn">Where the melody goes on after it; null when the piece ends there.</param>
/// <param name="Key">The key the stop is read in.</param>
/// <param name="NoteIds">The notes it rests on, a bar around it: a wrong one could make the stop, so with one still to check it is not told.</param>
internal sealed record PieceStop(Note Arrival, Tick? GoesOn, CloseKind Kind, MusicalKey Key, IReadOnlyList<string> NoteIds);

/// <summary>
/// Where the piece stops, read from the notes alone (stage 4 of 2.0; behavior.ru.md 6.8, item 10): the musician's phrases
/// are no input, so with none, or any, the stops are the same. The one reader of the stops every view shows; how a phrase
/// of the musician's own ends is <see cref="PhraseCloses"/>.
/// </summary>
/// <remarks>
/// <para>
/// A stop is a melody note of one of two kinds. Held: longer, to the next note, than what is around it (a beat at
/// least, half as long again as the middle length of the bar before and the bar after, no shorter than any after it, and
/// clearly longer than every one before or after; on tension, than every one on both sides), with the harmony under it: the
/// melody on the tonic over the key's own triad on its root, reached with the leading note in the bar before, is home; over
/// the dominant on its root it is tension, unless it steps to the tonic at once. Or left alone: the accompaniment stops
/// playing and the piece's opening starts again; the last note of the scale before it is read by its degree. A piece of
/// one line has no harmony to say it, so there more is asked of the note: half a bar at least, longer than every one on both
/// sides, and the tonic reached from the second degree or the leading note, or one of those two held: the fifth alone
/// may as well be the tonic chord's.
/// </para>
/// <para>
/// Every condition can only take a stop away: what they do not tell is no stop, never a guess. Pure and without floating
/// point: the same notes, meter and keys give the same stops.
/// </para>
/// </remarks>
internal static class PieceStops
{
    /// <summary>Fewer melody notes than this before a note, and nothing has been said that could stop there.</summary>
    private const int FewestBefore = 3;

    /// <summary>The stops in time order, at most one a melody note; none without notes or a key.</summary>
    /// <param name="keys">The key lane (<see cref="PieceDna.Keys"/>), the musician's keys in it.</param>
    /// <param name="own">The musician's chords, which are the harmony under a note where they set one.</param>
    public static IReadOnlyList<PieceStop> Read(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<DnaKey> keys, OwnReading? own = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(keys);
        if (keys.Count == 0)
        {
            return [];
        }

        Note[] line = MusicalIdeas.MelodyLine(notes);
        var melody = new Melody(line, new Sounding(notes, line), meter, keys, own ?? OwnReading.None);
        IEnumerable<PieceStop> held = Enumerable.Range(FewestBefore, Math.Max(0, line.Length - FewestBefore)).Select(melody.HeldAt).OfType<PieceStop>();
        return [.. held.Concat(melody.LeftAlone()).DistinctBy(static stop => stop.Arrival.Span.Onset).OrderBy(static stop => stop.Arrival.Span.Onset)];
    }

    /// <summary>The melody line with what sounds around it.</summary>
    private sealed class Melody(Note[] line, Sounding sounding, MeterMap meter, IReadOnlyList<DnaKey> keys, OwnReading own)
    {
        /// <summary>The stop at line note <paramref name="index"/> when it is held over a harmony that stops; null otherwise.</summary>
        public PieceStop? HeldAt(int index)
        {
            Note note = line[index];
            Bar bar = meter.BarAt(note.Span.Onset);
            MusicalKey key = KeyAt(note.Span.Onset);
            CloseKind kind = PhraseCloses.On(PhraseCloses.Degree(key, note.Pitch.MidiNumber));
            if (kind == CloseKind.None || !IsHeld(index, bar, kind))
            {
                return null;
            }

            Note[] under = sounding.In(note.Span.Onset.Value, note.Span.Onset.Value + Math.Min(bar.Signature.BeatTicks, Gap(index)));
            // A chord of the musician's is the harmony under the note, also where one line plays alone.
            OwnChord? chord = own.ChordAt(note.Span.Onset);
            bool stops = (sounding.HasAccompaniment || chord is not null, kind) switch
            {
                (false, CloseKind.Full) => StepsHome(index, key),
                (false, _) => PhraseCloses.Degree(key, note.Pitch.MidiNumber) is 2 or 7,
                (true, CloseKind.Full) => IsHome(under, chord, key) && ComesFromLeadingNote(note.Span.Onset.Value, bar, key),
                _ => IsDominant(under, chord, key),
            };
            return stops && !(kind == CloseKind.Half && ResolvesAtOnce(index, key))
                ? new PieceStop(note, index + 1 < line.Length ? line[index + 1].Span.Onset : null, kind, key, Around(note.Span.Onset.Value, Gap(index), bar.Span.Duration))
                : null;
        }

        /// <summary>The stops where the accompaniment plays nothing new for a bar or more and the piece's opening starts again.</summary>
        public IEnumerable<PieceStop> LeftAlone()
        {
            if (line.Length == 0 || IdeaFinder.Opening(line, meter, line[0].Span.Onset) is not { } opening)
            {
                yield break;
            }

            foreach (Recurrence again in StructureAnalyzer.FindRecurrences(line, opening, meter).Where(static again => again.IsExact))
            {
                long start = again.Span.Onset.Value;
                long bar = meter.BarAt(again.Span.Onset).Span.Duration;
                MusicalKey key = KeyAt(again.Span.Onset);
                if (!sounding.Enters(start - bar, start) || sounding.Enters(start, start + bar)
                    || line.LastOrDefault(note => note.Span.Onset.Value < start && PhraseCloses.Degree(key, note.Pitch.MidiNumber) is not null) is not { } last)
                {
                    continue;
                }

                CloseKind kind = PhraseCloses.On(PhraseCloses.Degree(key, last.Pitch.MidiNumber));
                if (kind != CloseKind.None && last.Span.Onset.Value >= start - bar)
                {
                    yield return new PieceStop(last, again.Span.Onset, kind, key, [.. Around(start, 0, bar).Concat(opening.Select(static note => note.Id)).Concat(again.NoteIds).Distinct(StringComparer.Ordinal)]);
                }
            }
        }

        /// <summary>What a held stop rests on: all that sounds from a bar before it to a bar after it, where every condition looks.</summary>
        private string[] Around(long at, long held, long bar) => [.. sounding.In(at - bar, at + held + bar).Select(static note => note.Id)];

        /// <summary>From the note's start to the next one's, or to where the piece falls silent.</summary>
        private long Gap(int index) => (index + 1 < line.Length ? line[index + 1].Span.Onset.Value : sounding.End) - line[index].Span.Onset.Value;

        private bool IsHeld(int index, Bar bar, CloseKind kind)
        {
            long gap = Gap(index);
            long at = line[index].Span.Onset.Value;
            bool alone = !sounding.HasAccompaniment;
            if (gap < bar.Signature.BeatTicks || (alone && gap * 2 < bar.Span.Duration))
            {
                return false;
            }

            var before = new List<long>();
            for (int i = index - 1; i >= 0 && line[i].Span.Onset.Value >= at - bar.Span.Duration; i--)
            {
                before.Add(Gap(i));
            }

            var after = new List<long>();
            for (int i = index + 1; i < line.Length && line[i].Span.Onset.Value < at + gap + bar.Span.Duration; i++)
            {
                after.Add(Gap(i));
            }

            long[] around = [.. before.Concat(after).Order()];
            return around.Length > 0 && 2 * gap >= 3 * around[(around.Length - 1) / 2]
                && after.All(other => other <= gap)
                && (kind == CloseKind.Full && !alone ? IsLonger(gap, before) || IsLonger(gap, after) : IsLonger(gap, before) && IsLonger(gap, after));
        }

        /// <summary>Longer by a quarter or more than every one of <paramref name="others"/>, so a played piece's uneven notes are not told apart.</summary>
        private static bool IsLonger(long gap, List<long> others) => others.All(other => other * 5 <= gap * 4);

        private MusicalKey KeyAt(Tick at) => (keys.LastOrDefault(key => key.Span.Onset <= at) ?? keys[0]).Key;

        /// <summary>The key's own triad, major or minor, on its root.</summary>
        private static bool IsHome(Note[] under, OwnChord? own, MusicalKey key) => own is { } named
            ? named.Root.PitchClass == key.TonicPitchClass && named.Quality is (ChordQuality.Major or ChordQuality.Minor)
            : Sits(under, key.TonicPitchClass, [0, 3, 4, 7]);

        /// <summary>The dominant on its root: its triad with the leading note, or with a seventh.</summary>
        private static bool IsDominant(Note[] under, OwnChord? own, MusicalKey key) => own is { } named
            ? named.Root.PitchClass == (key.TonicPitchClass + 7) % 12 && named.Quality is (ChordQuality.Major or ChordQuality.Dominant7)
            : Sits(under, key.TonicPitchClass + 7, [0, 4, 7, 10]);

        private static bool Sits(Note[] under, int root, int[] tones) =>
            under.Length > 1 && under.MinBy(static note => note.Pitch.MidiNumber)!.Pitch.PitchClass == root % 12
            && under.All(note => tones.Contains((note.Pitch.PitchClass - root + 24) % 12));

        private bool ComesFromLeadingNote(long at, Bar bar, MusicalKey key) =>
            sounding.In(at - bar.Span.Duration, at).Any(note => note.Pitch.PitchClass == (key.TonicPitchClass + 11) % 12);

        /// <summary>The last note before the tonic's own is the second degree or the leading note: the only cadence one line can show.</summary>
        private bool StepsHome(int index, MusicalKey key) =>
            line.Take(index).LastOrDefault(note => note.Pitch.PitchClass != key.TonicPitchClass) is { } before
            && PhraseCloses.Degree(key, before.Pitch.MidiNumber) is 2 or 7;

        private bool ResolvesAtOnce(int index, MusicalKey key) =>
            index + 1 < line.Length && line[index + 1].Pitch.PitchClass == key.TonicPitchClass
            && Math.Abs(line[index + 1].Pitch.MidiNumber - line[index].Pitch.MidiNumber) <= 2;
    }
}