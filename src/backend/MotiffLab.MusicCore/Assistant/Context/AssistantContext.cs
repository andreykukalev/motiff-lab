using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// What goes to the assistant with a question (decision record 0045, sections 2 and 3), built anew for each: a header that
/// says what the question is about and names the piece, three layers of parts that describe themselves
/// (<see cref="ContextParts"/>), and the app's own list of the music terms an answer may link (<see cref="AnswerTerms"/>,
/// "terms"), which says nothing of the piece. What is not here is not sent: no file or its name, no sound, no drawing, no
/// notes beyond the places asked about (all the piece's when that is what the musician attached), the places the question names and a draft's take.
/// </summary>
public static class AssistantContext
{
    /// <summary>The version of the context's shape.</summary>
    public const int Version = 4;

    /// <summary>Its version under <see cref="AssistantConsent.EarlierVersion"/>, which holds no <see cref="AttachedNotesPart"/> and is otherwise the same.</summary>
    private const int EarlierVersion = 3;

    /// <summary>Its fields, and nothing else: a turn with another is refused.</summary>
    private static readonly string[] s_fields = ["version", "question", "title", "composer", "bars", "layers", "terms"];

    /// <summary>The context of bars <paramref name="from"/> to <paramref name="to"/>, read whole, with <paramref name="question"/>'s own words, which may name other places.</summary>
    /// <exception cref="ArgumentException">The piece cannot be asked about there.</exception>
    public static JsonElement OfRange(AssistantPiece piece, int from, int to, string? question = null)
    {
        ArgumentNullException.ThrowIfNull(piece);
        return piece.RangeRefusal(from, to) is { } refusal
            ? throw new ArgumentException(refusal, nameof(to))
            : OfPlaces(piece, [TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, piece.Meter.GetBar(to).Span.End)], question)
                ?? throw new ArgumentException("The assistant is asked only about a piece with notes.", nameof(piece));
    }

    /// <summary>The context of a question about the whole piece: its facts and all its notes.</summary>
    /// <exception cref="ArgumentException">The piece has no notes.</exception>
    public static JsonElement OfPiece(AssistantPiece piece, string? question = null) =>
        OfPlaces(piece, [], question) ?? throw new ArgumentException("The assistant is asked only about a piece with notes.", nameof(piece));

    /// <summary>
    /// The context of a question about <paramref name="places"/> (none: the whole piece); null where there is none to give
    /// (<see cref="ContextQuestion.About"/>). It sets how far the tools read for the question.
    /// </summary>
    public static JsonElement? OfPlaces(AssistantPiece piece, IReadOnlyList<TickSpan> places, string? question = null) =>
        ContextQuestion.About(piece, places, question) is { } asked ? Of(asked) : null;

    /// <summary>Why <paramref name="context"/> may not go to the model under the consent to the list <paramref name="consent"/>, in English, or null: another version, a field or a part that list does not cover.</summary>
    internal static string? Refusal(JsonElement context, string consent)
    {
        int expected = consent == AssistantConsent.EarlierVersion ? EarlierVersion : Version;
        if (context.ValueKind != JsonValueKind.Object || !context.TryGetProperty("version", out JsonElement version) || version.ValueKind != JsonValueKind.Number || !version.TryGetInt32(out int number) || number != expected)
        {
            return $"The context is not version {expected}.";
        }

        if (context.EnumerateObject().FirstOrDefault(static field => !s_fields.Contains(field.Name, StringComparer.Ordinal)) is { Value.ValueKind: not JsonValueKind.Undefined } other)
        {
            return $"The consent does not cover \"{other.Name}\".";
        }

        return context.TryGetProperty("layers", out JsonElement layers) && layers.ValueKind == JsonValueKind.Object ? ContextParts.Refusal(layers, consent) : "The context has no layers.";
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
    /// "question": {"about": "place", "places", "draft" or "piece"; the place's own fields (<see cref="AskedPlace.Write"/>), or "places": those of
    /// each of several}, and for a draft "seenFirst", the number the musician sees at the place's first bar, where it is known; then "title" as the library shows it and "composer", null where none is given
    /// (<see cref="ConsentItem.Title"/>), and "bars" (<see cref="AnswerBars.Write"/>): the piece's, or a draft's base's.
    /// </summary>
    private static void Header(Utf8JsonWriter json, ContextQuestion question)
    {
        json.WriteStartObject("question");
        json.WriteString("about", question.Draft is not null ? "draft" : question.Places.Count switch { 0 => "piece", 1 => "place", _ => "places" });
        if (question.Places is [var only])
        {
            only.Write(json, question.Piece);
        }
        else if (question.Places.Count > 1)
        {
            json.WriteStartArray("places");
            foreach (AskedPlace place in question.Places)
            {
                json.WriteStartObject();
                place.Write(json, question.Piece);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        }

        if (question.Draft?.Place.BaseVariant.From.Bars is var (first, _))
        {
            json.WriteNumber("seenFirst", first);
        }

        json.WriteEndObject();
        PieceDetails? details = question.Piece.Project is { } project ? PieceDetails.Of(project) : null;
        json.WriteString("title", details?.Title.Value);
        json.WriteString("composer", details?.Composer?.Value);
        AnswerBars.Write(json, question.Draft?.Base ?? question.Piece);
    }
}