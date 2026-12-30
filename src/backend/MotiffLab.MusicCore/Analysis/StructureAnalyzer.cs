using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>Another place in the piece where the motif's line is heard with the same rhythm.</summary>
/// <param name="Span">From the first onset of the recurrence to the end of its last note.</param>
/// <param name="Transposition">Semitones from the motif to the recurrence: 0 for an exact recurrence, positive when higher.</param>
/// <param name="NoteIds">The line notes that make up the recurrence, in order.</param>
public sealed record Recurrence(TickSpan Span, int FirstBar, int LastBar, int Transposition, IReadOnlyList<string> NoteIds)
{
    /// <summary>How many notes of the motif are missing or other here, with the notes put in between: 0 for the motif as it is, at its pitch or another.</summary>
    public int Changes { get; init; }

    public bool IsExact => Transposition == 0 && Changes == 0;
}

/// <summary>Where the motif recurs, how the piece is phrased, and which bars bring new material.</summary>
/// <param name="Recurrences">In time order; the motif itself is not listed.</param>
/// <param name="Phrases">The musician's phrases, in time order; empty while they have set none.</param>
/// <param name="NewMaterialBars">Bars with notes that do not repeat an earlier bar, exactly or transposed.</param>
/// <param name="Facts">The facts, all in the structure lens: recurrences, phrases, new material.</param>
public sealed record StructureAnalysis(
    IReadOnlyList<Recurrence> Recurrences,
    IReadOnlyList<PhraseSpan> Phrases,
    IReadOnlyList<int> NewMaterialBars,
    IReadOnlyList<MotifFact> Facts);

/// <summary>
/// Repetition and phrasing around a motif (S1-A4): where the motif recurs in the piece, exactly or
/// transposed; the musician's phrases and their lengths; and which bars are new material. No AI: every
/// fact is measured from the notes and the phrase boundaries.
/// </summary>
/// <remarks>
/// <para>
/// The search runs on the notes that pass the motif's filter, for example the right hand, and
/// compares melody lines: the highest note at each onset. A recurrence has the same onsets
/// relative to its first note, with nothing starting in between, and every pitch moved by the same
/// number of semitones. Note lengths are not compared, so a recurrence played shorter or longer
/// still counts. Recurrences do not overlap the motif or each other. Where a motif of <see cref="MinNotesForChanged"/>
/// notes or more is not heard so, a place that keeps three quarters of its notes is a changed recurrence, the least
/// changed first: Für Elise's theme with another ending.
/// </para>
/// <para>
/// A bar repeats an earlier bar when its line has the same onsets from the bar line and the same
/// pitches, or the same intervals for a transposed repeat (two or more onsets). Bars with no onset
/// are neither new nor repeated.
/// </para>
/// <para>
/// Analysis is pure: the same notes, meter, selection and boundaries give the same result.
/// </para>
/// </remarks>
internal static partial class StructureAnalyzer
{
    /// <summary>A line of fewer notes matches too much of any piece to be worth searching for.</summary>
    public const int MinNotesForRecurrence = 3;

    /// <summary>A line of fewer notes is heard changed only where nothing ties the place to it.</summary>
    public const int MinNotesForChanged = 8;

    /// <param name="notes">The notes of the piece.</param>
    /// <param name="phrases">The musician's phrases (<see cref="PhraseSpan.Of"/>); with none, the phrase fact is left out, for none are found.</param>
    /// <param name="words">The language of the facts' text, bases and place labels; English by default.</param>
    public static StructureAnalysis Analyze(IEnumerable<Note> notes, MeterMap meter, MotifSelection selection, IReadOnlyList<PhraseSpan> phrases, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(selection);
        ArgumentNullException.ThrowIfNull(phrases);

        Note[] all = [.. notes];
        var chosenIds = selection.NoteIds.ToHashSet(StringComparer.Ordinal);
        Note[] motif = [.. all.Where(note => chosenIds.Contains(note.Id))];
        if (motif.Length == 0)
        {
            return new StructureAnalysis([], [], [], []);
        }

        Note[] scope = [.. all.Where(selection.Filter.Matches)];
        Note[] scopeLine = Line(scope);
        Note[] motifLine = Line(motif);
        IReadOnlyList<Recurrence> recurrences = Returns(scopeLine, motifLine, meter);
        IReadOnlyList<int> newBars = NewMaterial(scopeLine, meter);
        var measures = new Measures(
            recurrences,
            motifLine.Length,
            motifLine[0].Span.Onset,
            phrases,
            newBars,
            scopeLine.Select(note => meter.BarAt(note.Span.Onset).Number).Distinct().Count(),
            NewMaterialRuns(newBars, scopeLine, meter),
            scope.GroupBy(note => note.Span.Onset).Any(group => group.Count() > 1),
            selection.HandInferred);
        return new StructureAnalysis(recurrences, phrases, newBars, Facts(measures, words));
    }

    /// <summary>
    /// Bars of the whole piece whose line (the highest note at each onset) repeats no earlier bar, exactly or
    /// transposed: the new material lane of Piece DNA.
    /// </summary>
    public static IReadOnlyList<int> NewMaterialBars(IEnumerable<Note> notes, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        return NewMaterial(Line(notes), meter);
    }

    /// <summary>The highest note at each onset, in time order.</summary>
    internal static Note[] Line(IEnumerable<Note> notes) =>
        [.. notes
            .GroupBy(note => note.Span.Onset)
            .OrderBy(group => group.Key)
            .Select(group => group.OrderByDescending(note => note.Pitch.MidiNumber).ThenBy(note => note.Id, StringComparer.Ordinal).First())];

    /// <summary>Every other place of <paramref name="line"/> where <paramref name="motif"/> is heard, as it is or changed in some notes, in time order; none for one too short to look for.</summary>
    internal static IReadOnlyList<Recurrence> Returns(Note[] line, Note[] motif, MeterMap meter) =>
        motif.Length < MinNotesForRecurrence ? [] : WithChanged(FindRecurrences(line, motif, meter), line, motif, meter);

    /// <summary>The places the motif's line is heard as it is, at its pitch or another, in time order.</summary>
    internal static List<Recurrence> FindRecurrences(Note[] line, Note[] motif, MeterMap meter)
    {
        var found = new List<Recurrence>();
        Tick? previousLast = null;
        for (int i = 0; i + motif.Length <= line.Length; i++)
        {
            if (HeardAt(line, i, motif, mostChanges: 0) is not { } heard)
            {
                continue;
            }

            // Onsets decide overlap, so a recurrence may start while the motif's last note still rings.
            Note[] notes = heard.Notes;
            if (Meet(notes, motif) || notes[0].Span.Onset <= previousLast)
            {
                continue;
            }

            found.Add(Place(notes, motif, heard.Changes, meter));
            previousLast = notes[^1].Span.Onset;
        }

        return found;
    }

    /// <summary>The recurrences found, and the places the motif is heard changed in at most a quarter of its notes, the least changed first where two overlap; in time order.</summary>
    private static List<Recurrence> WithChanged(List<Recurrence> found, Note[] line, Note[] motif, MeterMap meter)
    {
        if (motif.Length < MinNotesForChanged)
        {
            return found;
        }

        var taken = found.Select(place => line.Where(note => note.Span.Onset >= place.Span.Onset).Take(motif.Length).ToArray()).Append(motif).ToList();
        foreach ((Note[] notes, int changes) in Enumerable.Range(0, line.Length)
            .Select(start => HeardAt(line, start, motif, motif.Length / 4))
            .OfType<(Note[] Notes, int Changes)>()
            .OrderBy(static heard => heard.Changes)
            .ThenBy(static heard => heard.Notes[0].Span.Onset))
        {
            if (!taken.Any(other => Meet(notes, other)))
            {
                taken.Add(notes);
                found.Add(Place(notes, motif, changes, meter));
            }
        }

        return [.. found.OrderBy(static place => place.Span.Onset)];
    }

    /// <summary>
    /// The line's notes where the motif is heard from line note <paramref name="start"/>, both walked by their onsets: a note
    /// at another pitch, one missing and one put in between are each a change; null for more than <paramref name="mostChanges"/>.
    /// </summary>
    private static (Note[] Notes, int Changes)? HeardAt(Note[] line, int start, Note[] motif, int mostChanges)
    {
        long offset = line[start].Span.Onset.Value - motif[0].Span.Onset.Value;
        int shift = line[start].Pitch.MidiNumber - motif[0].Pitch.MidiNumber;
        int changes = 0;
        int next = start;
        foreach (Note note in motif)
        {
            long onset = note.Span.Onset.Value + offset;
            while (next < line.Length && line[next].Span.Onset.Value < onset)
            {
                next++;
                changes++;
            }

            bool sounds = next < line.Length && line[next].Span.Onset.Value == onset;
            changes += sounds && line[next].Pitch.MidiNumber - note.Pitch.MidiNumber == shift ? 0 : 1;
            next += sounds ? 1 : 0;
            if (changes > mostChanges)
            {
                return null;
            }
        }

        return (line[start..next], changes);
    }

    /// <summary>Whether two runs of line notes overlap, by their onsets.</summary>
    private static bool Meet(Note[] one, Note[] other) =>
        one[0].Span.Onset <= other[^1].Span.Onset && one[^1].Span.Onset >= other[0].Span.Onset;

    private static Recurrence Place(Note[] notes, Note[] motif, int changes, MeterMap meter) => new(
        TickSpan.FromBounds(notes[0].Span.Onset, notes.Max(static note => note.Span.End)),
        meter.BarAt(notes[0].Span.Onset).Number,
        meter.BarAt(notes[^1].Span.Onset).Number,
        notes[0].Pitch.MidiNumber - motif[0].Pitch.MidiNumber,
        [.. notes.Select(static note => note.Id)])
    { Changes = changes };

    private static List<int> NewMaterial(Note[] line, MeterMap meter)
    {
        var exact = new HashSet<string>(StringComparer.Ordinal);
        var shapes = new HashSet<string>(StringComparer.Ordinal);
        var newBars = new List<int>();
        foreach (IGrouping<int, Note> bar in line.GroupBy(note => meter.BarAt(note.Span.Onset).Number))
        {
            Bar span = meter.GetBar(bar.Key);
            Note[] notes = [.. bar];
            (string pitches, string shape) = BarLine(span, notes);
            bool repeats = exact.Contains(pitches) || (notes.Length > 1 && shapes.Contains(shape));
            if (!repeats)
            {
                newBars.Add(bar.Key);
            }

            exact.Add(pitches);
            if (notes.Length > 1)
            {
                shapes.Add(shape);
            }
        }

        return newBars;
    }

    /// <summary>
    /// The two keys a bar's line is compared by: its onsets from the bar line with its pitches (an exact repeat), and with
    /// its intervals (a transposed repeat).
    /// </summary>
    internal static (string Pitches, string Shape) BarLine(Bar bar, IReadOnlyList<Note> notes)
    {
        string onsets = $"{bar.Span.Duration}:{string.Join(",", notes.Select(note => note.Span.Onset.Value - bar.Span.Onset.Value))}";
        string pitches = $"{onsets}/{string.Join(",", notes.Select(note => note.Pitch.MidiNumber))}";
        string shape = $"{onsets}/{string.Join(",", notes.Zip(notes.Skip(1), (from, to) => to.Pitch.MidiNumber - from.Pitch.MidiNumber))}";
        return (pitches, shape);
    }

    /// <summary>The runs of consecutive new bars, each with its time and the line notes in it that were compared.</summary>
    private static List<(int First, int Last, TickSpan Span, IReadOnlyList<string> NoteIds)> NewMaterialRuns(IReadOnlyList<int> newBars, Note[] line, MeterMap meter) =>
        [.. Words.Runs(newBars).Select(run =>
        {
            TickSpan bars = TickSpan.FromBounds(meter.GetBar(run.First).Span.Onset, meter.GetBar(run.Last).Span.End);
            IReadOnlyList<string> noteIds = [.. line.Where(note => bars.Contains(note.Span.Onset)).Select(note => note.Id)];
            return (run.First, run.Last, bars, noteIds);
        })];

    /// <summary>What the facts are written from (<c>StructureAnalyzer.Facts.cs</c>): the findings and the counts their sentences name.</summary>
    /// <param name="MotifNotes">Notes in the motif's line; at least one.</param>
    /// <param name="MotifStart">The first onset of the motif's line.</param>
    /// <param name="BarsWithNotes">Bars where a note of the searched line starts.</param>
    /// <param name="NewRuns">The runs of <paramref name="NewBars"/>, each with its time and line notes.</param>
    /// <param name="Chords">Notes of the searched scope sound together, so lines are the highest note at each onset.</param>
    /// <param name="HandInferred">The selection's hand is inferred.</param>
    private sealed record Measures(
        IReadOnlyList<Recurrence> Recurrences,
        int MotifNotes,
        Tick MotifStart,
        IReadOnlyList<PhraseSpan> Phrases,
        IReadOnlyList<int> NewBars,
        int BarsWithNotes,
        IReadOnlyList<(int First, int Last, TickSpan Span, IReadOnlyList<string> NoteIds)> NewRuns,
        bool Chords,
        bool HandInferred);
}