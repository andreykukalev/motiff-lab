using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Assistant.Drafts;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// What goes to the assistant with a question (decision record 0045, sections 2 and 3), built anew for each: a header that
/// says what the question is about and names the piece, three layers of parts that describe themselves
/// (<see cref="ContextParts"/>), and the app's own list of the music terms an answer may link (<see cref="AnswerTerms"/>,
/// "terms"), which says nothing of the piece. What is not here is not sent: no file or its name, no sound, no drawing, no
/// notes beyond the place asked about, the places the question names and a draft's take.
/// </summary>
public static class AssistantContext
{
    /// <summary>The version of the context's shape.</summary>
    public const int Version = 3;

    /// <summary>Its fields, and nothing else: a turn with another is refused.</summary>
    private static readonly string[] s_fields = ["version", "question", "title", "composer", "bars", "layers", "terms"];

    /// <summary>The context of bars <paramref name="from"/> to <paramref name="to"/>, read whole, with <paramref name="question"/>'s own words, which may name other places.</summary>
    /// <exception cref="ArgumentException">The piece cannot be asked about there.</exception>
    public static JsonElement OfRange(AssistantPiece piece, int from, int to, string? question = null)
    {
        ArgumentNullException.ThrowIfNull(piece);
        return piece.RangeRefusal(from, to) is { } refusal
            ? throw new ArgumentException(refusal, nameof(to))
            : OfQuestion(piece, TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, piece.Meter.GetBar(to).Span.End), AskScope.Selection, question)
                ?? throw new ArgumentException("The assistant is asked only about a piece with notes.", nameof(piece));
    }

    /// <summary>The context of a question about the whole piece: its facts, and no notes but those of the places the question names.</summary>
    /// <exception cref="ArgumentException">The piece has no notes.</exception>
    public static JsonElement OfPiece(AssistantPiece piece, string? question = null) =>
        OfQuestion(piece, null, AskScope.Selection, question) ?? throw new ArgumentException("The assistant is asked only about a piece with notes.", nameof(piece));

    /// <summary>
    /// The context of a question about <paramref name="selection"/> (null: the whole piece) in <paramref name="scope"/>; null
    /// where there is none to give (<see cref="ContextQuestion.About"/>). It sets how far the tools read for the question.
    /// </summary>
    public static JsonElement? OfQuestion(AssistantPiece piece, TickSpan? selection, AskScope scope, string? question = null) =>
        ContextQuestion.About(piece, selection, scope, question) is { } asked ? Of(asked) : null;

    /// <summary>The context of a question in a draft's place of the open <paramref name="piece"/>, at most 32 bars of the base and of the take each (<see cref="DraftScope.Of"/>).</summary>
    public static JsonElement OfDraft(AssistantPiece piece, DraftScope scope) => Of(ContextQuestion.InDraft(piece, scope));

    /// <summary>Why <paramref name="context"/> may not go to the model, in English, or null: another version, a field or a part the consent does not cover.</summary>
    internal static string? Refusal(JsonElement context)
    {
        if (context.ValueKind != JsonValueKind.Object || !context.TryGetProperty("version", out JsonElement version) || version.ValueKind != JsonValueKind.Number || !version.TryGetInt32(out int number) || number != Version)
        {
            return $"The context is not version {Version}.";
        }

        if (context.EnumerateObject().FirstOrDefault(static field => !s_fields.Contains(field.Name, StringComparer.Ordinal)) is { Value.ValueKind: not JsonValueKind.Undefined } other)
        {
            return $"The consent does not cover \"{other.Name}\".";
        }

        return context.TryGetProperty("layers", out JsonElement layers) && layers.ValueKind == JsonValueKind.Object ? ContextParts.Refusal(layers) : "The context has no layers.";
    }

    /// <summary>The context of <paramref name="question"/>.</summary>
    internal static JsonElement Of(ContextQuestion question)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            json.WriteNumber("version", Version);
            Header(json, question);
            json.WriteStartObject("layers");
            foreach (IGrouping<ContextLayer, ContextPart> layer in ContextParts.All.GroupBy(static part => part.Layer))
            {
                json.WriteStartArray(ContextParts.Id(layer.Key));
                foreach (ContextPart part in layer)
                {
                    part.Write(json, question);
                }

                json.WriteEndArray();
            }

            json.WriteEndObject();
            AnswerTerms.Write(json, question.Words);
            json.WriteEndObject();
        }

        using JsonDocument document = JsonDocument.Parse(buffer.ToArray());
        return document.RootElement.Clone();
    }

    /// <summary>
    /// "question": {"about": "place", "draft" or "piece", "bars"?: the place's, "own"?: the musician's phrase or part it is
    /// exactly, "name"?: the name they gave it}, then "title" as the library shows it and "composer", null where none is given
    /// (<see cref="ConsentItem.Title"/>), and "bars" (<see cref="AnswerBars.Write"/>): the piece's, or a draft's base's.
    /// </summary>
    private static void Header(Utf8JsonWriter json, ContextQuestion question)
    {
        json.WriteStartObject("question");
        json.WriteString("about", question.Draft is not null ? "draft" : question.Place is null ? "piece" : "place");
        if (question.Place is { } place)
        {
            JsonBars.Write(json, place);
        }

        if (question.Own is { } own)
        {
            json.WriteString("own", Named(own, question.Words));
            if ((own.Part is { } part ? part.Name : own.Phrase.Name) is { } name)
            {
                json.WriteString("name", name);
            }
        }

        json.WriteEndObject();
        PieceDetails? details = question.Piece.Project is { } project ? PieceDetails.Of(project) : null;
        json.WriteString("title", details?.Title.Value);
        json.WriteString("composer", details?.Composer?.Value);
        AnswerBars.Write(json, question.Draft?.Base ?? question.Piece);
    }

    /// <summary>«Фраза 2», «Часть 2а».</summary>
    private static string Named(OwnPlace own, Words words)
    {
        int number = own.Phrase.Number;
        return own.Part is { } part
            ? words.T($"Part {number}{OwnPhrases.Letter(part.Index, russian: false)}", $"Часть {number}{OwnPhrases.Letter(part.Index, russian: true)}")
            : words.T($"Phrase {number}", $"Фраза {number}");
    }
}