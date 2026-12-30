using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>One place a question is about: where it starts and ends, which may be inside its bars.</summary>
/// <param name="Bars">The bars it touches, first to last.</param>
/// <param name="Own">The musician's phrase or part it is exactly, or null.</param>
public sealed record AskedPlace(TickSpan Span, (int From, int To) Bars, OwnPlace? Own)
{
    internal static AskedPlace Of(AssistantPiece piece, TickSpan span) => new(span, piece.BarsOf(span), piece.OwnPhrases.Matching(span));

    /// <summary>
    /// "bars", "address"?: its own where it starts or ends inside a bar, "own"?: the musician's phrase or part it is, "name"?: the
    /// name they gave it.
    /// </summary>
    internal void Write(Utf8JsonWriter json, AssistantPiece piece)
    {
        JsonBars.Write(json, Bars);
        JsonBars.WriteAddress(json, piece, Span);
        if (Own is not { } own)
        {
            return;
        }

        json.WriteString("own", Named(own, piece.Words));
        if (Given(own) is { } name)
        {
            json.WriteString("name", name);
        }
    }

    /// <summary>The name the musician gave their phrase or part, else «Фраза 2», «Часть 2а».</summary>
    internal static string NameOf(OwnPlace own, Words words) => Given(own) ?? Named(own, words);

    private static string? Given(OwnPlace own) => own.Part is { } part ? part.Name : own.Phrase.Name;

    /// <summary>«Фраза 2», «Часть 2а».</summary>
    private static string Named(OwnPlace own, Words words)
    {
        int number = own.Phrase.Number;
        return own.Part is { } part
            ? words.T($"Part {number}{OwnPhrases.Letter(part.Index, russian: false)}", $"Часть {number}{OwnPhrases.Letter(part.Index, russian: true)}")
            : words.T($"Phrase {number}", $"Фраза {number}");
    }
}