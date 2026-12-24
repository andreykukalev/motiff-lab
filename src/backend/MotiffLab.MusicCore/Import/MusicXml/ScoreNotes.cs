using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>The sounding notes of a score: each chain of tied notes merged into one, on the canonical timeline, then as shared-model notes.</summary>
internal static class ScoreNotes
{
    /// <summary>
    /// The source notes of every part, ties merged, in time order (then part, pitch, measure and document order), with
    /// how many each part has and the written notes of each; reports notes widened from no length, rounded, and played at
    /// the assumed velocity.
    /// </summary>
    public static (List<MusicXmlNote> Notes, int[] Counts, List<MusicXmlWrittenNote> Written) SourceNotes(List<PartReader> parts, Func<int, QuarterFraction, QuarterFraction> at, ImportIssueCollector issues)
    {
        var chains = new List<(MusicXmlNote Note, List<PartNote> Pieces)>();
        var noteCounts = new int[parts.Count];
        foreach (PartReader part in parts)
        {
            List<TiedNote> merged = MergeTies(part, at, issues);
            noteCounts[part.Index] = merged.Count;
            foreach ((PartNote note, QuarterFraction onset, QuarterFraction noteEnd, List<PartNote> pieces) in merged)
            {
                QuarterFraction duration = noteEnd - onset;
                TickSpan span;
                bool exact;
                if (duration == QuarterFraction.Zero)
                {
                    issues.Add(ImportIssueKind.Repaired, MusicXmlIssueCodes.ZeroLengthWidened, part.Index);
                    span = new TickSpan(CanonicalTime.ToTick(onset).Tick, 1);
                    exact = false;
                }
                else
                {
                    ConvertedSpan converted = CanonicalTime.ToSpan(onset, noteEnd);
                    span = converted.Span;
                    exact = converted.IsExact;
                    if (!exact)
                    {
                        issues.Add(ImportIssueKind.Rounded, MusicXmlIssueCodes.NotesRounded);
                    }
                }

                chains.Add((new MusicXmlNote(
                    part.Index,
                    part.Id,
                    note.MeasureIndex,
                    note.NoteIndex,
                    note.Staff,
                    note.Voice,
                    note.Pitch,
                    note.Velocity ?? MusicXmlImport.DefaultVelocity,
                    note.Velocity is null,
                    onset,
                    duration,
                    span,
                    exact,
                    pieces.Count,
                    note.Writing.Tuplet,
                    note.Accent), pieces));
            }
        }

        chains.Sort((a, b) => InScoreOrder(a.Note, b.Note));
        List<MusicXmlNote> sourceNotes = [.. chains.Select(chain => chain.Note)];
        // A chain with a written note the file gave no length has no written notes: it is not written as printed.
        List<MusicXmlWrittenNote> written = [.. chains.SelectMany((chain, index) => chain.Pieces.Any(piece => piece.Duration == QuarterFraction.Zero)
            ? []
            : chain.Pieces.Select(piece => Written(index, piece, at)))];

        issues.Add(ImportIssueKind.Assumed, MusicXmlIssueCodes.VelocityDefault, count: sourceNotes.Count(note => note.IsVelocityAssumed));

        return (sourceNotes, noteCounts, written);
    }

    /// <summary>
    /// Merges each chain of tied notes in a part into its first note (S1-I2, AC-S1-02). A tie stop
    /// continues the open tie of the same pitch that ends where it starts, its own voice's first, else the one in the same
    /// voice and staff, else one of the staff's other voices that ended before it in this measure or the one before,
    /// as an arpeggio is held into a chord; with none, the note stays on its own and is reported.
    /// </summary>
    private static List<TiedNote> MergeTies(PartReader part, Func<int, QuarterFraction, QuarterFraction> at, ImportIssueCollector issues)
    {
        var merged = new List<TiedNote>();
        var open = new List<int>(); // indexes into merged of notes whose tie continues
        // In time order: a voice written earlier in the measure may hold a tie of one written after it.
        foreach ((PartNote note, QuarterFraction onset) in part.Notes.Select(note => (note, at(note.MeasureIndex, note.Offset))).OrderBy(note => note.Item2))
        {
            QuarterFraction end = onset + note.Duration;
            int match = note.TieStop ? OpenTie(merged, open, note, onset) : -1;
            if (match >= 0)
            {
                int target = open[match];
                TiedNote tied = merged[target];
                tied.Pieces.Add(note);
                merged[target] = tied with { End = end > tied.End ? end : tied.End };
                if (!note.TieStart)
                {
                    open.RemoveAt(match);
                }

                continue;
            }

            if (note.TieStop)
            {
                issues.Add(ImportIssueKind.Repaired, MusicXmlIssueCodes.TieWithoutStart, part.Index);
            }

            // A new note of the same pitch in the same voice ends a tie that was never stopped.
            open.RemoveAll(i => merged[i].Note.Pitch == note.Pitch && merged[i].Note.Voice == note.Voice && merged[i].Note.Staff == note.Staff);
            merged.Add(new TiedNote(note, onset, end, [note]));
            if (note.TieStart)
            {
                open.Add(merged.Count - 1);
            }
        }

        return merged;
    }

    /// <summary>Which of the open ties a tie stop continues, -1 for none.</summary>
    private static int OpenTie(List<TiedNote> merged, List<int> open, PartNote note, QuarterFraction onset)
    {
        List<TiedNote> ties = [.. open.Select(index => merged[index])];
        bool OnStaff(TiedNote tied) => tied.Note.Pitch == note.Pitch && tied.Note.Staff == note.Staff;
        int match = ties.FindIndex(tied => OnStaff(tied) && tied.Note.Voice == note.Voice && tied.End == onset);
        match = match >= 0 ? match : ties.FindIndex(tied => tied.Note.Pitch == note.Pitch && tied.End == onset);
        match = match >= 0 ? match : ties.FindIndex(tied => OnStaff(tied) && tied.Note.Voice == note.Voice);
        return match >= 0 ? match : ties.FindLastIndex(tied => OnStaff(tied) && tied.End < onset && note.MeasureIndex - tied.Pieces[^1].MeasureIndex <= 1);
    }

    /// <summary>Each part as imported: its names, its staves and how many notes it has.</summary>
    public static List<MusicXmlPartInfo> Parts(List<PartReader> parts, int[] noteCounts) => parts
        .Select(part => new MusicXmlPartInfo(part.Index, part.Id, part.Name, part.InstrumentName, part.Staves, noteCounts[part.Index]))
        .ToList();

    /// <summary>The source notes as the shared model's notes, numbered in their order.</summary>
    public static List<Note> Notes(List<MusicXmlNote> sourceNotes, List<MusicXmlPartInfo> parts) =>
        sourceNotes.Select((note, index) => ToNote(note, index, parts[note.Track])).ToList();

    /// <summary>A source note as the shared model's note: imported, with its hand on a grand staff and where it was written.</summary>
    private static Note ToNote(MusicXmlNote source, int index, MusicXmlPartInfo part) => new()
    {
        Id = $"n_{index + 1:D4}",
        Pitch = new Pitch(source.Pitch),
        Span = source.Span,
        Velocity = source.Velocity,
        Track = source.Track,
        Voice = int.TryParse(source.Voice, NumberStyles.None, CultureInfo.InvariantCulture, out int voice) && voice >= 1 ? voice : null,
        Hand = part.HasHands && source.Staff is 1 or 2
            ? new Attributed<Hand>(source.Staff == 1 ? Hand.Right : Hand.Left, Attribution.Imported)
            : null,
        Attribution = Attribution.Imported,
        Source = new MusicXmlSourceLocation(source.PartId, source.MeasureIndex, source.NoteIndex, source.Staff, source.Voice),
    };

    /// <summary>Time order, then part, pitch, measure and document order.</summary>
    private static int InScoreOrder(MusicXmlNote a, MusicXmlNote b) =>
        (a.Span.Onset, a.Track, a.Pitch, a.MeasureIndex, a.NoteIndex).CompareTo((b.Span.Onset, b.Track, b.Pitch, b.MeasureIndex, b.NoteIndex));

    /// <summary>One written note of a tied chain, where it lies and how it is written.</summary>
    private static MusicXmlWrittenNote Written(int sourceNote, PartNote piece, Func<int, QuarterFraction, QuarterFraction> at)
    {
        QuarterFraction onset = at(piece.MeasureIndex, piece.Offset);
        return new MusicXmlWrittenNote(sourceNote, piece.MeasureIndex, piece.NoteIndex, piece.Staff, piece.Voice, CanonicalTime.ToSpan(onset, onset + piece.Duration).Span, piece.Duration, piece.Writing);
    }

    /// <summary>A note with the written notes tied to it, the first included: exact onset and end.</summary>
    private sealed record TiedNote(PartNote Note, QuarterFraction Onset, QuarterFraction End, List<PartNote> Pieces);
}