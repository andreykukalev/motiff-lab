using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace MotiffLab.Api.OwnChatProbe;

/// <summary>
/// The probe's tools. The chat's: read the piece, read its saved notes, suggest a note. The card's alone, by «visibility» of MCP
/// Apps: say it was shown, and the two buttons; the server does not rely on that but on the note's code.
/// </summary>
internal sealed class ProbeTools(ProbeNotes notes, ProbeLog log)
{
    private const int LongestText = 600;
    private const string ForTheCard = """{"resourceUri": "ui://motiff-lab/note-card.html", "visibility": ["app"]}""";

    [McpServerTool(Name = "read_piece", Title = "Прочитать пьесу", ReadOnly = true, OpenWorld = false)]
    [Description("The musician's piece: its notes, phrases, what the app determined or assumes, and where the last conversation stopped. Read it before talking about the piece.")]
    public string ReadPiece()
    {
        log.Add("read_piece", "read");
        return ProbePiece.Told;
    }

    [McpServerTool(Name = "read_notes", Title = "Прочитать заметки", ReadOnly = true, OpenWorld = false)]
    [Description("The notes saved in the piece. A suggested note is here only after the musician has pressed «Сохранить» on its card.")]
    public string ReadNotes()
    {
        ProbeNote[] saved = notes.InPiece();
        log.Add("read_notes", $"{saved.Length} saved");
        return saved.Length == 0 ? "Заметок в пьесе нет." : string.Join('\n', saved.Select(static note => $"{note.Place}: {note.Text}"));
    }

    [McpServerTool(Name = "suggest_note", Title = "Предложить заметку", Destructive = false, OpenWorld = false)]
    [McpMeta("ui", JsonValue = """{"resourceUri": "ui://motiff-lab/note-card.html", "visibility": ["model"]}""")]
    [Description("Suggests a short note for the musician's piece and shows them a card with its text and place. It saves nothing: only the musician saves it, with the card's button. To change the text or the place, suggest the note again.")]
    public CallToolResult SuggestNote(
        [Description("The note's words, in the musician's language, at most 600 characters.")] string text,
        [Description("The phrase it belongs to, 1 to 4; leave out for the whole piece.")] int? phrase = null)
    {
        string words = text.Trim();
        bool leaked = notes.HoldsCode(words);
        if (words.Length is 0 or > LongestText || ProbePiece.Place(phrase) is not { } place)
        {
            log.Add("suggest_note", "refused", codeLeaked: leaked);
            return new() { IsError = true, Content = [new TextContentBlock { Text = "Нужен текст до 600 знаков и фраза от 1 до 4 или вся пьеса." }] };
        }

        ProbeNote note = notes.Suggest(place, words);
        log.Add("suggest_note", ProbeNotes.Waiting, codeLeaked: leaked);
        return new()
        {
            Content = [new TextContentBlock { Text = "Заметка предложена и ещё не сохранена: её сохранит только сам музыкант кнопкой «Сохранить» на карточке." }],
            StructuredContent = JsonSerializer.SerializeToElement(new { piece = ProbePiece.Title, place, text = words }),
            // Only the card gets it: what is in _meta is not for the model (MCP Apps, «Data Passing»). Whether that holds is what the probe asks.
            Meta = new JsonObject { ["code"] = note.Code },
        };
    }

    [McpServerTool(Name = "card_shown", ReadOnly = true, OpenWorld = false)]
    [McpMeta("ui", JsonValue = ForTheCard)]
    [Description("For the card only: it is on the screen.")]
    public CallToolResult CardShown(string code, string host, string platform)
    {
        string state = notes.StateOf(code);
        log.Add("card_shown", code.Length == 0 ? "no code" : state, $"{host} {platform}");
        return Standing(state);
    }

    [McpServerTool(Name = "save_note", Destructive = false, Idempotent = true, OpenWorld = false)]
    [McpMeta("ui", JsonValue = ForTheCard)]
    [Description("For the card's button «Сохранить» only.")]
    public CallToolResult SaveNote(string code) => Answered("save_note", code, ProbeNotes.Saved);

    [McpServerTool(Name = "dismiss_note", Destructive = false, Idempotent = true, OpenWorld = false)]
    [McpMeta("ui", JsonValue = ForTheCard)]
    [Description("For the card's button «Не надо» only.")]
    public CallToolResult DismissNote(string code) => Answered("dismiss_note", code, ProbeNotes.Dismissed);

    private CallToolResult Answered(string tool, string code, string answer)
    {
        string state = notes.Answer(code, answer);
        log.Add(tool, state);
        return Standing(state);
    }

    private static CallToolResult Standing(string state) => new()
    {
        Content = [new TextContentBlock { Text = state }],
        StructuredContent = JsonSerializer.SerializeToElement(new { state }),
    };
}