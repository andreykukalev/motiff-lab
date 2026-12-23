using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>A place of the piece an action names: bars, or one of the musician's own phrases or parts by its number.</summary>
/// <param name="Own">The phrase or the part, when the place is one.</param>
internal sealed record ActionPlace(TickSpan Span, OwnPlace? Own)
{
    /// <summary>{"bars": {"from", "to"} or null, "phrase": its number or null, "part": its letter or null}.</summary>
    public static ToolSchema Schema => ToolSchema.Object(
        ("bars", ToolSchema.OrNull(ToolArguments.BarsSchema), "The bars; null when the place is a phrase."),
        ("phrase", ToolSchema.OrNull(ToolSchema.Integer(1, AssistantTools.MaxBarNumber)), "The number of one of the musician's own phrases, as their part \"phrases\" lists it; null when the place is bars."),
        ("part", ToolSchema.OrNull(ToolSchema.Text("^[A-Za-zА-Яа-я0-9]{1,2}$")), "With a phrase: the letter of one of its parts; null for the whole phrase."));

    /// <summary>The place <paramref name="parameters"/> (<see cref="Schema"/>) name in <paramref name="piece"/>, or why there is none.</summary>
    public static (ActionPlace? Place, string? Refusal) Of(AssistantPiece piece, JsonElement parameters)
    {
        JsonElement bars = parameters.GetProperty("bars"), phrase = parameters.GetProperty("phrase"), part = parameters.GetProperty("part");
        Words w = piece.Words;
        if (phrase.ValueKind == JsonValueKind.Null)
        {
            return bars.ValueKind == JsonValueKind.Null || part.ValueKind != JsonValueKind.Null
                ? (null, w.T("A place is bars, or a phrase by its number with or without a part.", "Место — это такты или фраза по номеру, целиком или одной частью."))
                : InBars(piece, bars.GetProperty("from").GetInt32(), bars.GetProperty("to").GetInt32());
        }

        return bars.ValueKind != JsonValueKind.Null
            ? (null, w.T("A place is bars or a phrase, not both.", "Место — это такты или фраза, а не то и другое."))
            : InPhrases(piece, phrase.GetInt32(), part.GetString());
    }

    /// <summary>Writes "<paramref name="name"/>": {"onset", "end"} in ticks, "from" and "to" in bars, and for the musician's own place its "phrase" and "part".</summary>
    public void Write(Utf8JsonWriter json, string name, AssistantPiece piece)
    {
        (int from, int to) = piece.BarsOf(Span);
        json.WriteStartObject(name);
        json.WriteNumber("onset", Span.Onset.Value);
        json.WriteNumber("end", Span.End.Value);
        json.WriteNumber("from", from);
        json.WriteNumber("to", to);
        if (Own is { } own)
        {
            json.WriteNumber("phrase", own.Phrase.Number);
            if (own.Part is { } part)
            {
                json.WriteString("part", OwnPhrases.Letter(part.Index, piece.Words.IsRussian));
            }
        }

        json.WriteEndObject();
    }

    private static (ActionPlace? Place, string? Refusal) InBars(AssistantPiece piece, int from, int to)
    {
        if (piece.OutsideRefusal(from, to) is { } refusal)
        {
            return (null, refusal);
        }

        // The last bar may run past the piece's end, where nothing can be marked.
        Tick onset = piece.Meter.GetBar(from).Span.Onset, end = piece.Meter.GetBar(to).Span.End;
        var span = TickSpan.FromBounds(onset, end > piece.Piece.End && piece.Piece.End > onset ? piece.Piece.End : end);
        return (new ActionPlace(span, piece.OwnPhrases.Matching(span)), null);
    }

    private static (ActionPlace? Place, string? Refusal) InPhrases(AssistantPiece piece, int number, string? letter)
    {
        Words w = piece.Words;
        IReadOnlyList<OwnPhrase> phrases = piece.OwnPhrases.Phrases;
        if (phrases.FirstOrDefault(phrase => phrase.Number == number) is not { } phrase)
        {
            return (null, phrases.Count == 0
                ? w.T("The musician has marked no phrases in this piece.", "В этой пьесе музыкант не отметил фраз.")
                : w.T($"There is no phrase {number}: the musician has marked {phrases.Count}.", $"Фразы {number} нет: музыкант отметил фраз: {phrases.Count}."));
        }

        if (letter is null)
        {
            return (new ActionPlace(phrase.Span, new OwnPlace(phrase, null)), null);
        }

        return phrase.Parts.FirstOrDefault(part => part.IsNamed(letter)) is { } part
            ? (new ActionPlace(part.Span, new OwnPlace(phrase, part)), null)
            : (null, phrase.Parts.Count == 0
                ? w.T($"Phrase {number} is not divided into parts.", $"Фраза {number} не разделена на части.")
                : w.T($"Phrase {number} has no part \"{letter}\": it has {phrase.Parts.Count}.", $"Во фразе {number} нет части «{letter}»: частей {phrase.Parts.Count}."));
    }
}
