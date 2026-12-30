using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Assistant.Ready;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The assistant's calls (version 0.6, 0028; within contract 12): the tool registry on piece 0, and on an open piece a
/// tool run, the facts digest and note addresses. Nothing here talks to a model or changes the piece: a tool answers what
/// it read or its drafts, and the app shows a draft for the player to accept.
/// </summary>
internal static class AssistantRequest
{
    /// <summary>assistant.tools: {"tools": [{name, kind, description, parameters}]}, the same for every request.</summary>
    private static string Tools() => Answer.Write(AssistantTools.WriteCatalogue);

    /// <summary>
    /// assistant.consent {"agreed"?: {"version", "provider"}, "provider"?}: the consent the assistant asks for now, for the model of
    /// the company "provider" where the musician chose one of their own, and what is new since the one agreed to
    /// (<see cref="AssistantConsent.Write"/>).
    /// </summary>
    private static string Consent(Request request)
    {
        Request? agreed = request.Has("agreed") ? request.Object("agreed") : null;
        return Answer.Write(json => AssistantConsent.Write(json, agreed is null ? null : new ConsentGiven(agreed.Required("version"), agreed.Text("provider")), request.Text("provider")));
    }

    /// <summary>The assistant's calls on piece 0 (<see cref="CallRegistry.WithoutPiece"/>).</summary>
    public static readonly FacadeCall<MusicCoreFacade>[] CallsWithoutPiece =
    [
        new("assistant.tools", static (_, _) => Tools()),
        new("assistant.consent", static (_, request) => Consent(request)),
    ];

    /// <summary>The assistant's calls on an open piece (<see cref="CallRegistry.OnPiece"/>), on what its tools read of it.</summary>
    public static readonly FacadeCall<AssistantPiece>[] Calls =
    [
        new("assistant.call", static (piece, request) => Run(request, piece)),
        new("assistant.digest", static (piece, request) => Digest(request, piece)),
        new("assistant.address", static (piece, request) => Address(request, piece)),
        new("assistant.context", static (piece, request) => Context(request, piece)),
        new("assistant.ready", static (piece, request) => Ready(request, piece)),
    ];

    /// <summary>
    /// assistant.call {"tool", "parameters"}: the tool's answer, {"tool", "kind", "ok"} with "refusal" or "result" and
    /// "drafts". A refusal is an answer, not an error: it is what a model is told back. A call that says what a question was
    /// asked about, as assistant.context takes it ("selection", "wholePiece", "question"), is the model's and reads only as
    /// far as that question does (<see cref="ToolReach"/>); a mark goes only where that question, or the one "before" it in
    /// the conversation, names (<see cref="MotiffLab.MusicCore.Assistant.Actions.MusicianSaid"/>). An action is not carried out here: its "action" is for the device.
    /// </summary>
    private static string Run(Request request, AssistantPiece piece)
    {
        if (request.Has("question") || request.Has("selection") || request.Has("wholePiece"))
        {
            _ = Asked(request, piece);
        }

        return Answered(request, piece);
    }

    /// <summary>The tool's answer on <paramref name="piece"/>, as far as its reach goes.</summary>
    internal static string Answered(Request request, AssistantPiece piece)
    {
        string tool = request.Required("tool");
        ToolResult result = Result(request, tool, piece);
        return Answer.Write(json => AssistantTools.WriteResult(json, piece, tool, result));
    }

    /// <summary>The answer of the call "tool" with "parameters" on <paramref name="piece"/>, of the tools offered there.</summary>
    internal static ToolResult Result(Request request, string tool, AssistantPiece piece) =>
        OfferedTools.Call(piece, tool, request.Element("parameters") ?? EmptyObject());

    /// <summary>
    /// A draft an answer names by its call, "tool", "parameters" and "index", made again over the notes as they are, to
    /// be heard or accepted; refused when the call no longer makes it. Nothing is applied.
    /// </summary>
    internal static AssistantDraft Draft(Request request, AssistantPiece piece)
    {
        JsonElement parameters = request.Element("parameters") ?? throw FacadeException.BadRequest("Send \"parameters\", the tool's.");
        return new SessionDraft("d1", request.Required("tool"), parameters, request.Int("index") ?? 0, DraftState.Proposed).Make(piece)
            ?? throw FacadeException.Unavailable(piece.Words.T("This draft no longer fits the notes. Ask again.", "Этот черновик больше не подходит к нотам. Спросите ещё раз."));
    }

    /// <summary>assistant.digest {"bars": {"from", "to"}, "hand"}: {"digest": …} of the bars, or of the whole piece without "bars".</summary>
    private static string Digest(Request request, AssistantPiece piece)
    {
        FactsDigest digest;
        if (request.Has("bars"))
        {
            Request bars = request.Object("bars");
            int from = bars.Int("from") ?? throw FacadeException.BadRequest("\"bars\" needs \"from\".");
            int to = bars.Int("to") ?? throw FacadeException.BadRequest("\"bars\" needs \"to\".");
            if (piece.RangeRefusal(from, to) is { } refusal)
            {
                throw FacadeException.BadRequest(refusal);
            }

            digest = FactsDigest.OfRange(piece, from, to, request.Enum<Hand>("hand"));
        }
        else
        {
            digest = FactsDigest.OfPiece(piece);
        }

        return Answer.Write(json =>
        {
            json.WritePropertyName("digest");
            digest.Write(json);
        });
    }

    /// <summary>
    /// assistant.context {"selection": {"onset", "end"} in ticks, or absent for nothing selected; "wholePiece": the player
    /// chose the whole piece for this selection; "question": its words; "observations"?: the
    /// text of the musician's observations' file}: {"context": …}, what a turn sends as its "context"
    /// (<see cref="AssistantContext"/>); an error when the selection spans more bars than a place may hold.
    /// </summary>
    private static string Context(Request request, AssistantPiece piece)
    {
        ContextQuestion question = Asked(request, piece);
        question.Observations = ObservationsRequest.Told(request);
        return Answer.Write(json =>
        {
            json.WritePropertyName("context");
            AssistantContext.Of(question).WriteTo(json);
        });
    }

    /// <summary>The question a request is about; it sets how far <paramref name="piece"/>'s tools read.</summary>
    private static ContextQuestion Asked(Request request, AssistantPiece piece)
    {
        if (piece.Notes.Count == 0)
        {
            throw FacadeException.BadRequest(piece.Words.T("The assistant is asked only about a piece with notes.", "Ассистента спрашивают только о пьесе с нотами."));
        }

        TickSpan? selection = Selection(request);
        return ContextQuestion.About(piece, selection, AskScope.Choose(request.Bool("wholePiece") ?? false, selection), request.Text("question"), request.Text("before"))
            ?? throw FacadeException.BadRequest(piece.Words.T("Select fewer bars: a question takes at most 32.", "Выделите меньше тактов: вопрос берёт не больше 32."));
    }

    /// <summary>"selection": {"onset", "end"} in ticks; null for nothing selected.</summary>
    private static TickSpan? Selection(Request request)
    {
        if (!request.Has("selection"))
        {
            return null;
        }

        Request span = request.Object("selection");
        long onset = span.Long("onset") ?? throw FacadeException.BadRequest("\"selection\" needs \"onset\".");
        long end = span.Long("end") ?? throw FacadeException.BadRequest("\"selection\" needs \"end\".");
        return onset >= 0 && end > onset ? TickSpan.FromBounds(new Tick(onset), new Tick(end)) : throw FacadeException.BadRequest("A selection ends after it starts.");
    }

    /// <summary>
    /// assistant.ready {"selection"?} (the whole piece without it): {"questions": [{"id", "question", "listed", "text", "answer"}]}, the
    /// questions the app answers itself about that place, each with its answer in the shape of a model's (docs/assistant-answer.md)
    /// and as the markup a conversation keeps (<see cref="ReadyAnswers"/>). None for a piece without notes.
    /// </summary>
    private static string Ready(Request request, AssistantPiece piece)
    {
        TickSpan? selection = Selection(request);
        return Answer.Write(json =>
        {
            json.WriteStartArray("questions");
            foreach (ReadyAnswer ready in ReadyAnswers.Of(piece, selection))
            {
                ready.Write(json);
            }

            json.WriteEndArray();
        });
    }

    /// <summary>assistant.address {"address": "6.L.1"} or {"noteId"}: {"address", "noteId"}, so the app highlights the note an answer names.</summary>
    private static string Address(Request request, AssistantPiece piece)
    {
        if (request.Text("noteId") is { } id)
        {
            string address = piece.Addresses.TextOf(id) ?? throw FacadeException.BadRequest($"Note {id} is not in the piece.");
            return Answer.Write(json =>
            {
                json.WriteString("address", address);
                json.WriteString("noteId", id);
            });
        }

        string text = request.Required("address");
        Note note = piece.Addresses.Resolve(text, piece.Words, out string? reason) ?? throw FacadeException.BadRequest(reason!);
        return Answer.Write(json =>
        {
            json.WriteString("address", piece.Addresses.TextOf(note.Id));
            json.WriteString("noteId", note.Id);
        });
    }

    private static JsonElement EmptyObject()
    {
        using JsonDocument empty = JsonDocument.Parse("{}");
        return empty.RootElement.Clone();
    }
}