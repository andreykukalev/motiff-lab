using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// Where the bass of a hand's broken chords stands: an Alberti bass, an arpeggio, a chord broken in triplets each stand on the
/// note they start from, their lowest, and a bar has as many as its bass has notes. The bass is the note written, so a chord
/// in inversion keeps the bass it has, and the harmony is not named. Unlike <see cref="HandFigures"/>, which names what a hand
/// plays in a bar, a bar is read whole or not at all: where a note could as well be a bass of its own, nothing is said.
/// Pure.
/// </summary>
internal static class BrokenBass
{
    /// <summary>The fewest notes that break a chord.</summary>
    public const int FewestNotes = 3;

    /// <summary>The smallest distance of a chord's note from the bass under it; one a step above it is the next note of a bass line.</summary>
    private const int SmallestLeap = 3;

    /// <summary>How far over the bass the note lies that an Alberti figure comes back to, at most: with an octave or more (C c G c) the note between is a bass in turn with the first.</summary>
    private const int AlbertiSpan = 10;

    private static readonly ChordQuality[] s_triads = [ChordQuality.Major, ChordQuality.Minor, ChordQuality.Diminished, ChordQuality.Augmented];

    /// <summary>The sevenths a chord's root in the bass makes certain by their tritone. In the others lie two plain chords (A minor and C in Am7).</summary>
    private static readonly ChordQuality[] s_dominants = [ChordQuality.Dominant7, ChordQuality.HalfDiminished7, ChordQuality.Diminished7];

    /// <summary>
    /// The broken chords of <paramref name="line"/> in order, each from its bass on, every note in one of them; a long note that
    /// ends the line on a bass of its own stands alone. Null where it is no line of broken chords, or not a clear one.
    /// </summary>
    /// <param name="line">What the hand plays one after another in <paramref name="bar"/>, each less than a quarter after the one before.</param>
    public static IReadOnlyList<IReadOnlyList<Note>>? Figures(IReadOnlyList<Note> line, Bar bar)
    {
        ArgumentNullException.ThrowIfNull(line);
        bool endsLong = line.Count > 0 && line[^1].Span.Duration >= CanonicalTime.TicksPerQuarter;
        Note[] broken = [.. line.SkipLast(endsLong ? 1 : 0)];
        if (broken.Length < FewestNotes || broken.Any(note => note.Span.End > bar.Span.End) || HoldsAVoice(line))
        {
            return null;
        }

        long pulse = FeltPulse.IsCompound(bar.Signature) ? FeltPulse.Ticks(bar.Signature) : Math.Min(bar.Signature.BeatTicks, CanonicalTime.TicksPerQuarter);
        List<List<Note>> figures = [];
        foreach (Note[] cell in Cells(broken, bar, Unit(broken, bar, pulse)))
        {
            if (figures.Count == 0 || Begins(figures[^1], cell))
            {
                figures.Add([]);
            }

            figures[^1].AddRange(cell);
        }

        bool clear = figures.All(figure => IsClear(figure, bar, pulse)) && (!endsLong || PitchOf(line[^1]) == PitchOf(figures[^1][0]) || Begins(figures[^1], [line[^1]]));
        return !clear ? null : endsLong ? [.. figures, [line[^1]]] : figures;
    }

    /// <summary>Whether a note is held while the next one comes and goes: it is a voice of its own, not a part of the figure.</summary>
    private static bool HoldsAVoice(IReadOnlyList<Note> line) => line.Zip(line.Skip(1)).Any(static pair => pair.First.Span.End >= pair.Second.Span.End);

    /// <summary>The stretch a chord is broken over: the pulse, two pulses of an even bar or the bar, the first with room for <see cref="FewestNotes"/> of the line.</summary>
    private static long Unit(IReadOnlyList<Note> line, Bar bar, long pulse)
    {
        long room = FewestNotes * (line[^1].Span.Onset.Value - line[0].Span.Onset.Value) / (line.Count - 1);
        return pulse >= room ? pulse
            : 2 * pulse >= room && bar.Signature.BarTicks % (2 * pulse) == 0 ? 2 * pulse
            : bar.Signature.BarTicks;
    }

    private static IEnumerable<Note[]> Cells(IEnumerable<Note> notes, Bar bar, long unit) =>
        notes.GroupBy(note => (note.Span.Onset.Value - bar.Origin) / unit).Select(static cell => cell.ToArray());

    /// <summary>
    /// Whether <paramref name="cell"/> starts a bass of its own and does not go on with <paramref name="figure"/>. It does from its
    /// lowest note, where that is lower than the bass so far, or higher and either the two make no one chord or it has the notes of a
    /// figure itself (E C G C after C G E G). An arpeggio that climbs on into it goes on, and so does C E G E G E in two threes.
    /// </summary>
    private static bool Begins(List<Note> figure, Note[] cell)
    {
        int first = PitchOf(cell[0]), bass = PitchOf(figure[0]), top = figure.Max(PitchOf);
        if (first > cell.Min(PitchOf))
        {
            return false;
        }

        bool climbsOn = first > top && PitchOf(figure[^1]) == top;
        bool swings = cell.Length > 1 && IsInner(PitchOf(figure[^1]), first, PitchOf(cell[1]), bass) && cell.All(note => figure.Exists(other => PitchOf(other) == PitchOf(note)));
        return first < bass
            || (first <= top && !IsChord([.. Classes(figure), .. Classes(cell)]))
            || (first > bass && cell.Length >= FewestNotes && !climbsOn && !swings);
    }

    private static bool IsClear(List<Note> figure, Bar bar, long pulse)
    {
        int bass = PitchOf(figure[0]);
        HashSet<int> classes = Classes(figure);
        return figure.Count >= FewestNotes && classes.Count > 1 && IsChord(classes)
            && figure.All(note => PitchOf(note) == bass || PitchOf(note) - bass >= SmallestLeap)
            && figure.Zip(figure.Skip(1)).All(static pair => Math.Abs(PitchOf(pair.First) - PitchOf(pair.Second)) > 1)
            && !DipsToAnotherBass(figure)
            && (Fits(classes, s_triads) || IsRooted(classes, bass) || !HasAnotherBass(figure, [.. Cells(figure, bar, pulse)]));
    }

    /// <summary>
    /// Whether the line goes down to a note over the bass and up again, and that note may be a bass in its turn: not the bass an octave
    /// up, nor a note the figure has passed already, nor the one inner note of an Alberti figure, E in <c>C G E G</c>.
    /// </summary>
    private static bool DipsToAnotherBass(List<Note> figure)
    {
        int bass = PitchOf(figure[0]);
        int? inner = null;
        for (int i = 1; i + 1 < figure.Count; i++)
        {
            (int before, int here, int after) = (PitchOf(figure[i - 1]), PitchOf(figure[i]), PitchOf(figure[i + 1]));
            if (here == bass)
            {
                inner = null;
            }
            else if (here < before && here < after && (here - bass) % 12 != 0 && !figure.Take(i).Any(note => PitchOf(note) == here))
            {
                if (!IsInner(before, here, after, bass) || inner is not null)
                {
                    return true;
                }

                inner = here;
            }
        }

        return false;
    }

    /// <summary>Whether <paramref name="here"/> lies between the same note struck twice, as the inner note of an Alberti figure on <paramref name="bass"/> does.</summary>
    private static bool IsInner(int before, int here, int after, int bass) => before == after && here < after && after - bass <= AlbertiSpan;

    /// <summary>
    /// Whether a pulse inside the figure may bring a bass of its own: it starts from its lowest note and brings a new tone.
    /// Not so the third under the note an Alberti bass comes back to, G in <c>D G F G</c>.
    /// </summary>
    private static bool HasAnotherBass(List<Note> figure, Note[][] pulses)
    {
        bool suspended = !Fits(Classes(figure), [.. s_triads, .. s_dominants, ChordQuality.Major7, ChordQuality.Minor7]);
        int at = 0;
        for (int i = 0; i < pulses.Length; at += pulses[i++].Length)
        {
            Note[] pulse = pulses[i];
            if (i == 0 || PitchOf(pulse[0]) == PitchOf(figure[0]) || PitchOf(pulse[0]) > pulse.Min(PitchOf) || Classes(pulse).IsSubsetOf(Classes(figure.Take(at))))
            {
                continue;
            }

            bool returns = at + 1 == figure.Count || IsInner(PitchOf(figure[at - 1]), PitchOf(pulse[0]), PitchOf(figure[at + 1]), PitchOf(figure[0]));
            if (suspended || !returns)
            {
                return true;
            }
        }

        return false;
    }

    private static int PitchOf(Note note) => note.Pitch.MidiNumber;

    private static HashSet<int> Classes(IEnumerable<Note> notes) => [.. notes.Select(static note => note.Pitch.PitchClass)];

    private static bool IsChord(HashSet<int> classes) => Fits(classes, Enum.GetValues<ChordQuality>());

    /// <summary>Whether the notes are a triad, or a seventh with a tritone, on <paramref name="bass"/>.</summary>
    private static bool IsRooted(HashSet<int> classes, int bass) => s_triads.Concat(s_dominants).Any(quality => classes.All(new ChordLabel(bass % 12, quality).Contains));

    private static bool Fits(HashSet<int> classes, IEnumerable<ChordQuality> qualities) =>
        qualities.Any(quality => Enumerable.Range(0, 12).Any(root => classes.All(new ChordLabel(root, quality).Contains)));
}