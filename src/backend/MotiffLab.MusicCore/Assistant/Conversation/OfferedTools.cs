using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Assistant.Conversation;

/// <summary>
/// The tools the model may call for a question, by where it is asked (decision record 0045, section 6): over the piece it
/// reads, checks and proposes drafts of notes; in a draft's place it reads the place's base and proposes what the draft's
/// own steps do. The server offers and the device runs by the same list.
/// </summary>
public static class OfferedTools
{
    /// <summary>The most tool calls the model may make while answering one question (0028 section 4).</summary>
    public const int MostToolCalls = 8;

    private static readonly string[] s_readInDraft = ["facts.get", "notes.list", "harmony.chords"];

    private static readonly IReadOnlyList<AssistantTool> s_ofDraft =
        [.. AssistantTools.All.Where(static tool => s_readInDraft.Contains(tool.Name, StringComparer.Ordinal)), .. AssistantTools.InDraft];

    /// <summary>The tools offered, in the catalogue's order.</summary>
    public static IReadOnlyList<AssistantTool> Of(bool inDraft) => inDraft ? s_ofDraft : AssistantTools.All;

    /// <summary>Writes them as the model is given them: "tools": [{name, kind, description, parameters}], the same each time.</summary>
    public static void WriteCatalogue(Utf8JsonWriter json, bool inDraft) => AssistantTools.WriteTools(json, Of(inDraft));

    /// <summary>Whether the question of <paramref name="context"/> is asked in a draft's place.</summary>
    public static bool InDraft(JsonElement context) =>
        context.ValueKind == JsonValueKind.Object && context.TryGetProperty("question", out JsonElement question) && AnswerGround.Text(question, "about") == "draft";

    /// <summary>The answer of a call the model made: refused when the tool is not offered where <paramref name="piece"/> stands, else <see cref="AssistantTools.Call"/>'s.</summary>
    internal static ToolResult Call(AssistantPiece piece, string tool, JsonElement arguments) =>
        Refusal(tool, piece.Draft is not null, piece.Words) is { } refusal ? ToolResult.Refused(refusal) : AssistantTools.Call(piece, tool, arguments);

    /// <summary>Why <paramref name="tool"/> may not be called there, as the model is told; null when it may.</summary>
    private static string? Refusal(string tool, bool inDraft, Words words)
    {
        if (Of(inDraft).Any(offered => offered.Name == tool))
        {
            return null;
        }

        return inDraft
            ? words.T($"There is no tool \"{tool}\" in a draft's place.", $"В месте черновика нет инструмента «{tool}».")
            : words.T($"There is no tool \"{tool}\" for this question.", $"Для этого вопроса нет инструмента «{tool}».");
    }
}