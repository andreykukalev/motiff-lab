using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Assistant.Repairs;

/// <summary>One way to repair a flagged bar: its id, its title for a button, and the draft (the notes before and after, as corrections).</summary>
/// <param name="Id">Stable for the same notes, for example "barTooLong.doubled.7.R.4".</param>
internal sealed record RepairCandidate(string Id, string Title, AssistantDraft Draft);

/// <summary>The repairs music-core offers for one Check flag, best first, or why it offers none.</summary>
/// <param name="NoneReason">Why there is no safe candidate, in the player's language; null when there are candidates.</param>
internal sealed record RepairOptions(CheckFlag Flag, IReadOnlyList<RepairCandidate> Candidates, string? NoneReason)
{
    /// <summary>The flagged bar, whole, which a repair reads and changes; empty for a bar outside the piece.</summary>
    public TickSpan Measure { get; init; }
}

/// <summary>
/// Repairs by Check reason, with no AI (0028 section 6; the AI companion study, section 2.2): for a flagged bar, the
/// engine works out concrete candidates from the flag's reason, each a draft of note corrections the player hears and
/// accepts or dismisses. A reason the notes alone cannot settle gets no candidate and says why, rather than a guess.
/// Corrections never change the bars (the meter), a note's hand or the Check flag itself: the player resolves the flag.
/// Pure: the same notes and flag give the same candidates in the same order.
/// </summary>
internal static partial class CheckRepairs
{
    /// <summary>The most candidates offered for one flag.</summary>
    public const int MostCandidates = 3;

    /// <summary>The tool name a repair draft carries.</summary>
    public const string Tool = "repair.candidates";

    /// <summary>The repairs for <paramref name="flag"/> in <paramref name="piece"/>.</summary>
    public static RepairOptions For(AssistantPiece piece, CheckFlag flag)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(flag);
        Words w = piece.Words;
        if (flag.Bar < piece.FirstBar || flag.Bar > piece.LastBar)
        {
            return None(flag, w.Say("assistant.assistantPiece.thePieceHasBarsTo", ("firstBar", piece.FirstBar), ("lastBar", piece.LastBar)));
        }

        var context = new RepairContext(piece, flag);
        (IReadOnlyList<RepairCandidate> candidates, string? none) = flag.Reason switch
        {
            CheckReason.BarTooLong => TooLong(context),
            CheckReason.RecordingBarLength => context.Bar.Span.End > context.End || context.Overrun ? TooLong(context) : ([], ShortReason(w)),
            CheckReason.BarTooShort => ([], ShortReason(w)),
            CheckReason.StavesDiffer => StavesDiffer(context),
            CheckReason.OutOfPianoRange => OutOfRange(context),
            CheckReason.PartSeam => Seam(context),
            CheckReason.TempoUncertain => Snapped(context),
            CheckReason.DenseCluster => Crowded(context),
            CheckReason.GraceNotes => ([], w.Say("assistant.checkRepairs.graceNotesAreKeptBeside")),
            CheckReason.PageQuality => ([], w.Say("assistant.checkRepairs.theWholePageWasRead")),
            CheckReason.EnginesDisagree => ([], w.Say("assistant.checkRepairs.theEnginesReadThisBar")),
            CheckReason.ReadAgain => ([], w.Say("assistant.checkRepairs.onlyYouCanTellWhich")),
            CheckReason.MarkUnfit => ([], w.Say("assistant.checkRepairs.theReadingCouldNotTake")),
            CheckReason.CorrectionUnfit => ([], w.Say("assistant.checkRepairs.onlyYouKnowWhichReading")),
            CheckReason.HandsGuessed => ([], w.Say("assistant.checkRepairs.correctionsChangeANotesPitch")),
            CheckReason.RecordingOctave => ([], w.Say("assistant.checkRepairs.theRecordingTellsWhichHand")),
            CheckReason.ReferenceLeft or CheckReason.ReferenceBack or CheckReason.ReferenceJump => ([], w.Say("assistant.checkRepairs.correctionsChangeNotesNotThe")),
            _ => throw new ArgumentOutOfRangeException(nameof(flag), flag.Reason, "Unknown Check reason."),
        };
        RepairOptions options = candidates.Count > 0 ? new RepairOptions(flag, [.. candidates.Take(MostCandidates)], null) : None(flag, none!);
        return options with { Measure = context.Bar.Span };
    }

    private static RepairOptions None(CheckFlag flag, string reason) => new(flag, [], reason);

    private static string ShortReason(Words w) => w.Say("assistant.checkRepairs.theBarItselfIsShorter");

    /// <summary>A candidate from the notes before and after, or null when the result breaks an operation rule (range, grid, crossing) or changes nothing.</summary>
    private static RepairCandidate? Candidate(RepairContext context, string id, string title, IReadOnlyList<Note> before, IEnumerable<Note> after)
    {
        Note[] result = [.. after];
        RuleReport rules = OperationRules.Check(before, result, context.Piece.Words);
        if (rules.Violation is not null)
        {
            return null;
        }

        Variation variation = VariationFacts.Build(Tool, context.Bar.Span, before, result, new HashSet<KeepProperty>(), rules.Flags, null, context.Piece.Meter, context.Piece.Words);
        var draft = new AssistantDraft(Tool, before, variation) { Title = title };
        return draft.IsEmpty ? null : new RepairCandidate($"{ToolSchema.Camel(context.Flag.Reason.ToString())}.{id}", title, draft);
    }

    /// <summary>The note moved earlier by <paramref name="ticks"/>, marked as the player's edit.</summary>
    private static Note Earlier(Note note, long ticks) => note with { Span = new TickSpan(new Tick(note.Span.Onset.Value - ticks), note.Span.Duration), Attribution = Attribution.UserEdited };

    private static Note Lasting(Note note, long duration) => note with { Span = new TickSpan(note.Span.Onset, duration), Attribution = Attribution.UserEdited };
}

/// <summary>
/// The flagged bar as a repair reads it: the bar as it was read, however long, where it would end in its signature, its
/// notes by line (hand, or track without hands) and the address book.
/// </summary>
internal sealed class RepairContext
{
    public RepairContext(AssistantPiece piece, CheckFlag flag)
    {
        Piece = piece;
        Flag = flag;
        Bar = piece.Meter.GetBar(flag.Bar);
        End = Bar.Span.Onset.Offset(Math.Min(Bar.Span.Duration, Bar.Signature.BarTicks));
        Notes = [.. piece.Notes.Where(note => Bar.Span.Contains(note.Span.Onset)).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        Lines = [.. Notes.GroupBy(static note => (note.Hand?.Value, note.Hand is null ? note.Track : 0)).Select(static line => line.ToArray())];
    }

    public AssistantPiece Piece { get; }

    public CheckFlag Flag { get; }

    public Bar Bar { get; }

    /// <summary>Where the bar ends in its signature: before its own end when the scan read it too long.</summary>
    public Tick End { get; }

    /// <summary>The bar's notes in time order, then by pitch.</summary>
    public IReadOnlyList<Note> Notes { get; }

    /// <summary>The notes of each hand (or track), each line in time order.</summary>
    public IReadOnlyList<Note[]> Lines { get; }

    /// <summary>Whether a line's notes reach past the end of a bar of the signature.</summary>
    public bool Overrun => Lines.Any(line => line.Max(static note => note.Span.End) > End);

    public string Address(Note note) => Piece.Addresses.TextOf(note.Id) ?? note.Pitch.ToString();
}