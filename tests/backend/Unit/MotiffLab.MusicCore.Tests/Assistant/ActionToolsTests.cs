using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// The assistant as an action interface (#582 item 17.3, the lead's decision 3): the model chooses a catalogue operation
/// with in-range parameters, music-core makes the draft, and the device makes it again from the call when the player
/// accepts. A tie the reading lost is joined; a call out of range never runs.
/// </summary>
public class ActionToolsTests
{
    /// <summary>Bar 1 of 3/4: E5 C5 C5 (the two Cs a tie the reading lost); bar 2: C5 for two beats, then D5.</summary>
    private static AssistantPiece Piece() => Open(Score(Note("E", 5, 2) + Note("C", 5, 2) + Note("C", 5, 2), Note("C", 5, 4) + Note("D", 5, 2)));

    private static System.Text.Json.JsonElement Join(string address, int to = 2) => Json($$"""{"bars": {"from": 1, "to": {{to}}}, "address": "{{address}}"}""");

    [Fact]
    public void Joining_a_tie_holds_the_first_note_through_the_second_and_removes_it()
    {
        AssistantPiece piece = Piece();

        ToolResult result = AssistantTools.Call(piece, "notes.join", Join("1.R.2", to: 1));

        AssistantDraft draft = Assert.Single(result.Drafts);
        Assert.Equal([DraftEditKind.Remove, DraftEditKind.Change], draft.Edits.Select(edit => edit.Kind));
        DraftEdit held = draft.Edits[1];
        Assert.Equal(held.Before!.Value.Span.Onset, held.After!.Value.Span.Onset);
        Assert.Equal(2 * held.Before.Value.Span.Duration, held.After.Value.Span.Duration);
        Assert.Equal(piece.Addresses.Resolve("1.R.3", Words.English, out _)!.Id, draft.Edits[0].NoteId);

        Assert.Equal(piece.Meter.GetBar(1).Span, draft.Measure(piece.Meter));

        // Across the bar line too: the last C of bar 1 and the C that starts bar 2.
        AssistantDraft across = Assert.Single(AssistantTools.Call(piece, "notes.join", Join("1.R.3")).Drafts);
        Assert.Equal(TickSpan.FromBounds(piece.Meter.GetBar(1).Span.Onset, piece.Meter.GetBar(2).Span.End), across.Measure(piece.Meter));
        Assert.Equal(5, piece.Notes.Count);
    }

    [Fact]
    public void A_note_with_nothing_to_tie_to_or_outside_the_bars_is_refused_with_the_reason()
    {
        AssistantPiece piece = Piece();

        Assert.Contains("No note of the same pitch starts where 1.R.1 ends", AssistantTools.Call(piece, "notes.join", Join("1.R.1")).Refusal, StringComparison.Ordinal);
        Assert.Contains("No note of the same pitch", AssistantTools.Call(piece, "notes.join", Join("1.R.3", to: 1)).Refusal, StringComparison.Ordinal);
        Assert.Contains("text matching", AssistantTools.Call(piece, "notes.join", Json("""{"bars": {"from": 1, "to": 2}, "address": "C5"}""")).Refusal, StringComparison.Ordinal);
    }

    [Fact]
    public void A_call_out_of_range_or_of_a_tool_not_offered_is_answered_with_the_reason()
    {
        ToolCall[] calls = [new("c1", "repair.candidates", Json("""{"bar": 100000, "reason": "barTooLong"}""")), new("c2", "place.take", Json("{}")), new("c3", "no.such", Json("{}"))];

        string[] refusals = [.. TurnRunner.Run(Piece(), calls, 0).Select(static outcome => outcome.Content.GetProperty("refusal").GetString()!)];

        Assert.Contains("\"bar\" must be a whole number from 0 to 9999", refusals[0], StringComparison.Ordinal);
        Assert.Equal(["There is no tool \"place.take\" for this question.", "There is no tool \"no.such\" for this question."], refusals[1..]);
    }

    [Fact]
    public void The_device_makes_the_draft_again_from_the_call_and_not_once_the_notes_changed()
    {
        AssistantPiece piece = Piece();
        AssistantSession session = AssistantSession.Start().Ask("Tie the two Cs.");
        ToolCall call = new("c1", "notes.join", Join("1.R.2"));
        session = session.Called([call]).Resulted(TurnRunner.Run(piece, [call], 0));

        SessionDraft kept = Assert.Single(session.Drafts);
        AssistantDraft made = kept.Make(piece)!;
        Assert.Equal(AssistantTools.Call(piece, "notes.join", Join("1.R.2")).Drafts[0].Edits, made.Edits);

        // The notes changed under it (both Cs after 1.R.2 gone): the call makes no draft any more, so none can be accepted.
        string[] gone = [piece.Addresses.Resolve("1.R.3", Words.English, out _)!.Id, piece.Addresses.Resolve("2.R.1", Words.English, out _)!.Id];
        AssistantPiece changed = new(piece.Piece, [.. piece.Notes.Where(note => !gone.Contains(note.Id))], []);
        Assert.Null(kept.Make(changed));
    }
}