using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Ready;

/// <summary>A question the app answers itself, with its answer.</summary>
/// <param name="Id">What an action names it by (<see cref="AnswerAction.Question"/>): "place.harmony".</param>
/// <param name="Text">The answer as markup, which the conversation keeps and a later question of the musician's own sends.</param>
internal sealed record ReadyAnswer(string Id, string Question, AssistantAnswer Answer)
{
    public string Text { get; } = AnswerMarkupWriter.Write(Answer);

    /// <summary>Offered among the ready questions; false for one asked only from under another's answer.</summary>
    public bool Listed { get; init; } = true;

    public void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("id", Id);
        json.WriteString("question", Question);
        json.WriteBoolean("listed", Listed);
        json.WriteString("text", Text);
        json.WritePropertyName("answer");
        Answer.Write(json);
        json.WriteEndObject();
    }
}

/// <summary>
/// The assistant's ready questions (kit «Полка», «Ассистент», canvas B-04, NT-13, NT-14, B-05): what music-core's own analysis answers
/// about a place, several or the whole piece, with no model, no network and nothing sent. Only the questions it can answer there are
/// told; what it worked out from the notes is said as a likelihood («Похоже, …»), and what it cannot tell is said so. Pure.
/// </summary>
internal static class ReadyAnswers
{
    /// <summary>The questions about <paramref name="places"/>, or about the whole piece without any, in the order they are offered.</summary>
    public static IReadOnlyList<ReadyAnswer> Of(AssistantPiece piece, IReadOnlyList<TickSpan> places)
    {
        ArgumentNullException.ThrowIfNull(piece);
        if (piece.Notes.Count == 0)
        {
            return [];
        }

        var reading = new ReadyReading(piece);
        return places switch
        {
            [] => new PieceAnswers(reading).All(),
            [var only] => new PlaceAnswers(reading, only).All(),
            _ => new PlacesAnswers(reading, places).All(),
        };
    }
}