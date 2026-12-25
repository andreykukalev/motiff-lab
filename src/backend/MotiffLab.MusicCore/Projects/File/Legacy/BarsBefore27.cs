using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.File.Legacy;

/// <summary>A bar as it was counted before version 27: the printed bar it was a part of, and the first and last of that bar's beats it held.</summary>
internal readonly record struct EarlierBar(int Bar, int From, int To);

/// <summary>
/// The bars of a file before version 27, when a bar printed longer than its time signature was counted as two or three
/// (decision record 0047). What a file keeps by tick or by note stands on its music as it is; what it keeps by a bar's
/// number (a scan's confirmed bars and marks, the bars to check, a comparison's bars, a draft fragment's) takes the
/// number of the printed bar, and a stroke kept against a part of one stands at the same moment of the whole bar.
/// </summary>
internal sealed class BarsBefore27
{
    /// <summary>The printed bar each earlier number was a part of, in order from the first bar's.</summary>
    private readonly List<Bar> _printed;

    private readonly int _first;

    private BarsBefore27(MeterMap meter, List<Bar> bars)
    {
        _first = meter.FirstBarNumber;
        _printed = [.. bars.SelectMany(static bar => Enumerable.Repeat(bar, Parts(bar)))];
    }

    /// <summary>The project of a file before version 27 with its bars as they are printed.</summary>
    internal static Project Migrated(Project project)
    {
        Dictionary<string, BarsBefore27> bars = [];
        HashSet<string> named = Named(project);
        if (project.HasNotes && named.Contains(project.NotesId) && Of(project.FileName, project.Source) is { } working)
        {
            project = project with { Scan = working.Renumbered(project.Scan) };
            // The bars of a version put together are its own: the file keeps them as they were (decision record 0024).
            if (project.Assembly.Applied is null)
            {
                bars[project.NotesId] = working;
                project = project with
                {
                    Check = working.Renumbered(project.Check),
                    Marks = working.Moved(project.Marks),
                    Performances = [.. project.Performances.Select(working.Renumbered)],
                };
            }
        }

        foreach (OtherNotes notes in project.Sources.Notes.Where(notes => named.Contains(notes.Id)))
        {
            if (Of(notes.FileName, notes.Music) is { } other)
            {
                bars[notes.Id] = other;
            }
        }

        return bars.Count == 0 ? project : project with
        {
            Transcription = Renumbered(project.Transcription, bars),
            Sources = project.Sources with
            {
                Notes = [.. project.Sources.Notes.Select(notes => (bars.GetValueOrDefault(notes.Id)?.Renumbered(notes) ?? notes) with { Transcription = Renumbered(notes.Transcription, bars) })],
            },
            Drafts = [.. project.Drafts.Select(draft => Renumbered(draft, bars))],
        };
    }

    /// <summary>The notes the file keeps anything of by a bar's number or a stroke's bar: they are read here for it alone, as opening them reads them again.</summary>
    private static HashSet<string> Named(Project project)
    {
        IEnumerable<string?> named =
        [
            NamesOwnBars(project) ? project.NotesId : null,
            .. project.Sources.Notes.Where(static notes => notes.Scan is not null || notes.Check is { Count: > 0 } || notes.Marks.Ink.Count > 0).Select(static notes => notes.Id),
            .. project.Sources.Notes.Select(static notes => notes.Transcription).Append(project.Transcription).Select(static heard => heard?.Bars?.Reference?.Notes),
            .. project.Drafts.SelectMany(static draft => draft.Places.SelectMany(static place => place.Variants).Concat(draft.Shelf))
                .Where(static variant => variant.From.Project is null).Select(static variant => variant.From.Notes),
        ];
        return [.. named.OfType<string>()];
    }

    /// <summary>Whether the file keeps anything of the working notes by a bar, beside what drafts and frames name.</summary>
    private static bool NamesOwnBars(Project project) => project.Scan is not null || project.Check is { Count: > 0 } || project.Marks.Ink.Count > 0
        || project.Performances.Any(static saved => saved.Dismissed.Count > 0 || saved.Taken.Count > 0 || saved.Merge is not null);

    /// <summary>The notes' bars as they were counted; null when none is longer than its signature, so every number is as it was.</summary>
    private static BarsBefore27? Of(string fileName, byte[] music)
    {
        ImportedPiece? piece = PieceImporter.Import(fileName, music).Piece;
        List<Bar> bars = piece is null ? [] : [.. piece.Meter.BarsBefore(piece.End)];
        return bars.Any(static bar => Parts(bar) > 1) ? new BarsBefore27(piece!.Meter, bars) : null;
    }

    /// <summary>The bars as they were counted, each with the printed bar it was a part of; none when none is longer than its signature.</summary>
    internal static IReadOnlyList<EarlierBar> Of(MeterMap meter, Tick end)
    {
        List<Bar> printed = [.. meter.BarsBefore(end)];
        return printed.TrueForAll(static bar => Parts(bar) == 1) ? [] : [.. printed.SelectMany(static bar =>
        {
            int beats = bar.Signature.Numerator, all = (int)((bar.Span.Duration + bar.Signature.BeatTicks - 1) / bar.Signature.BeatTicks);
            return Enumerable.Range(0, Parts(bar)).Select(part => new EarlierBar(bar.Number, (part * beats) + 1, Parts(bar) == 1 ? beats : Math.Min((part + 1) * beats, all)));
        })];
    }

    /// <summary>How many bars a printed one was counted as.</summary>
    private static int Parts(Bar bar) => (int)((bar.Span.Duration + bar.Signature.BarTicks - 1) / bar.Signature.BarTicks);

    /// <summary>The printed bar an earlier number was a part of; past the last bar, as many bars after it as it was.</summary>
    private int Number(int bar) => bar < _first ? bar : bar - _first < _printed.Count ? _printed[bar - _first].Number : bar - _first - _printed.Count + 1 + _printed[^1].Number;

    /// <summary>Whether an earlier number was of a printed bar's beginning, where a scan's check spoke of the whole bar.</summary>
    private bool IsBeginning(int bar) => bar <= _first || Number(bar - 1) != Number(bar);

    private OtherNotes Renumbered(OtherNotes notes) => notes with { Scan = Renumbered(notes.Scan), Check = Renumbered(notes.Check), Marks = Moved(notes.Marks) };

    private ScanOrigin? Renumbered(ScanOrigin? scan) => scan is null ? null : scan.WithConfirmed(scan.ConfirmedBars.Where(IsBeginning).Select(Number)) with
    {
        Marks = ScanOrigin.Ordered(scan.Marks
            .Select(mark => new ReadingMark(mark.Kind, Number(mark.Bar), Number(mark.Last), mark.Staff, mark.Value))
            .DistinctBy(static mark => (mark.Kind, mark.Bar, mark.Staff))),
    };

    /// <summary>The flags on their printed bars: two of one reason on the parts of one bar are one, resolved when both were.</summary>
    private IReadOnlyList<CheckFlag>? Renumbered(IReadOnlyList<CheckFlag>? check) => check is null ? null :
        [.. check.GroupBy(flag => (Bar: Number(flag.Bar), flag.Source, flag.Reason))
            .Select(static same => new CheckFlag(same.Key.Bar, same.Key.Source, same.Key.Reason, same.All(static flag => flag.Resolved)))];

    /// <summary>A comparison's bars; what was taken into the parts of one bar is what was taken into it.</summary>
    private SavedPerformance Renumbered(SavedPerformance saved) => saved with
    {
        Dismissed = [.. saved.Dismissed.Select(Number).Distinct()],
        Taken = [.. saved.Taken.GroupBy(taken => Number(taken.Bar)).Select(static parts => Whole(parts.Key, parts))],
        Merge = saved.Merge is not { } merge ? null : merge with
        {
            Decisions = [.. merge.Decisions.GroupBy(decision => Number(decision.Bar)).Select(static parts => new MergeDecision(
                parts.Key,
                parts.Any(static part => part.Choice == MergeChoice.Own) ? MergeChoice.Own : parts.First().Choice,
                Whole(parts.Key, parts.Select(static part => part.Own).OfType<TakenBar>())))],
        },
    };

    private static TakenBar Whole(int bar, IEnumerable<TakenBar> parts) => new(bar, [.. parts.SelectMany(static part => part.Removed)], [.. parts.SelectMany(static part => part.Added)]);

    /// <summary>The strokes against the printed bars: one on a part of a bar as far across the whole as its moment is.</summary>
    private Marks Moved(Marks marks) => marks.WithInkAsWritten(marks.Ink.Select(stroke =>
    {
        Bar bar = _printed.LastOrDefault(printed => printed.Span.Onset <= stroke.Bar);
        if (bar.Span.Duration <= 0 || Parts(bar) == 1 || !bar.Span.Contains(stroke.Bar))
        {
            return stroke;
        }

        double length = Math.Min(bar.Signature.BarTicks, bar.Span.End.Value - stroke.Bar.Value) / (double)bar.Span.Duration;
        double before = (stroke.Bar.Value - bar.Span.Onset.Value) / (double)bar.Span.Duration;
        // In a line's margin the share is counted from the line's edge, not from the bar's beginning.
        double across = stroke.Margin == StrokeMargin.Left || stroke.U < 0 ? stroke.U * length
            : stroke.Margin == StrokeMargin.Right || stroke.U > 1 ? 1 + ((stroke.U - 1) * length)
            : before + (stroke.U * length);
        return new InkStroke(stroke.Id, stroke.Tool, stroke.Colour, stroke.Size, bar.Span.Onset, across, stroke.V, stroke.Points, stroke.Pressure) { Margin = stroke.Margin };
    }));

    /// <summary>What was heard with its frame's bars named as the Notes it was taken from print them (decision record 0037).</summary>
    private static TranscriptionOrigin? Renumbered(TranscriptionOrigin? heard, Dictionary<string, BarsBefore27> bars) =>
        heard?.Bars is not { Reference: { Notes: { } notes } reference } grid || bars.GetValueOrDefault(notes) is not { } counted ? heard : heard with
        {
            Bars = grid with { Reference = reference with { Numbers = [.. reference.Numbers.Select(number => number with { Printed = number.Printed is { } bar ? counted.Number(bar) : null })] } },
        };

    /// <summary>The draft with the bars its fragments were copied from, of this piece's notes.</summary>
    private static Draft Renumbered(Draft draft, Dictionary<string, BarsBefore27> bars)
    {
        DraftVariant Variant(DraftVariant variant) => variant.From is { Project: null, Bars: var (first, last) } source && bars.GetValueOrDefault(source.Notes) is { } counted
            ? new DraftVariant(variant.Id, variant.AddedAt, source with { Bars = (counted.Number(first), counted.Number(last)) }, variant.Provenance, variant.Music) { Anchors = variant.Anchors }
            : variant;
        return new Draft(draft.Id, draft.Name, draft.CreatedAt,
            [.. draft.Places.Select(place => new DraftPlace(place.Id, place.Base, [.. place.Variants.Select(Variant)]) { Marks = place.Marks, Bridge = place.Bridge })],
            [.. draft.Shelf.Select(Variant)], draft.Steps, draft.Next)
        { Guitar = draft.Guitar };
    }
}