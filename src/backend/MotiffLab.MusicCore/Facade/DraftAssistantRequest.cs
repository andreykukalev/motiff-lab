using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Drafts;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The assistant's calls in a draft (decision record 0034, section 6; version 1.2, within contract 13): what a turn sends
/// about a place, a tool run on it, and the player's «Принять» of what a tool proposed; a new try it proposes is put by drafts.try with the proposal's "offer". Each names the place by "draft",
/// "place" and, optionally, "variant" (the variant built from; else the place's first that is not its base). Nothing here
/// talks to a model; only <see cref="Accept"/> changes the draft, and only as the player asks.
/// </summary>
internal static class DraftAssistantRequest
{
    /// <summary>
    /// drafts.context {"observations"?, as assistant.context takes it}: {"context": …}, what a turn in the draft sends as its "context":
    /// the place's facts, its base's notes and the variant's, and the piece as for any question; a bad request for a place or a variant of more than 32 bars.
    /// </summary>
    public static string Context(OpenPiece owner, Request request)
    {
        ContextQuestion question = ContextQuestion.InDraft(owner.Assistant, ScopeOf(owner, request));
        question.Observations = ObservationsRequest.Told(request);
        return Answer.Write(json =>
        {
            json.WritePropertyName("context");
            AssistantContext.Of(question).WriteTo(json);
        });
    }

    /// <summary>
    /// drafts.call {"tool", "parameters", "now"?}: the tool's answer as assistant.call gives it, run on the place (its
    /// base for a piece's reading tools); a draft's tool proposes as one entry of "drafts" (<see cref="DraftProposal.Write"/>).
    /// </summary>
    public static string Call(OpenPiece owner, Request request) => AssistantRequest.Answered(request, ScopeOf(owner, request).Base);

    /// <summary>
    /// drafts.accept {"tool", "parameters", "now"}: «Принять» — the same call made again on the draft as it is now
    /// and what it proposes kept: its steps, marked as the assistant's, or a bridge place and its base. Answers the sources
    /// with "draft", "place", "steps" (the numbers of the steps it added), "structure" and, for a bridge, "base"; a bad request
    /// when the call no longer proposes anything (the draft changed under it). Undone by drafts.undo, as one.
    /// </summary>
    public static string Accept(OpenPiece owner, Request request)
    {
        DraftProposal proposal = Proposal(owner, request);
        IReadOnlyList<PlaceTrial> stood = owner.Project.Tries;
        string answer = owner.Changed(request, piece => piece.ChangeDraft(proposal.After.Id, _ => proposal.After), json =>
        {
            json.WriteString("draft", proposal.After.Id);
            json.WriteString("place", proposal.Place);
            JsonWrite.Numbers(json, "steps", [.. proposal.Steps.Select(static step => step.Number)]);
            json.WriteBoolean("structure", proposal.Structure);
            if (proposal.Structure)
            {
                json.WriteString("base", proposal.After.FindPlace(proposal.Place)!.Base);
            }
        });
        if (proposal.Structure)
        {
            owner.Sources.KeepDraftBefore(proposal.Before, proposal.After, [.. stood.Except(owner.Project.Tries)]);
        }

        return answer;
    }

    /// <summary>What the call "tool" with "parameters" proposes on the place now; a bad request when it refuses or proposes nothing.</summary>
    public static DraftProposal Proposal(OpenPiece owner, Request request)
    {
        DraftScope scope = ScopeOf(owner, request);
        ToolResult result = AssistantRequest.Result(request, request.Required("tool"), scope.Base);
        return result.Proposal ?? throw FacadeException.BadRequest(result.Refusal ?? owner.Words.T("The call proposes nothing to accept.", "Этот вызов ничего не предлагает."));
    }

    private static DraftScope ScopeOf(OpenPiece owner, Request request)
    {
        try
        {
            return DraftScope.Of(owner.Project, request.Required("draft"), request.Required("place"), request.Text("variant"), request.Now(), owner.Words, owner.Ids, place => DraftAccompanimentRequest.ChordsOf(owner, place));
        }
        catch (Exception exception) when (exception is KeyNotFoundException or ArgumentException or InvalidOperationException)
        {
            throw FacadeException.BadRequest(exception.Message);
        }
    }
}