using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>How the answers tell where a place of the piece is: by its bars, and by the address the screen and a screen reader have for it.</summary>
internal static class PlaceAnswer
{
    /// <summary>A span with the bars it covers, as the drawers list a mark: "span": {onset, end}, "bars": {first, last}.</summary>
    public static void Bars(Utf8JsonWriter json, TickSpan span, MeterMap meter)
    {
        Answer.Span(json, "span", span);
        json.WriteStartObject("bars");
        json.WriteNumber("first", meter.BarAt(span.Onset).Number);
        json.WriteNumber("last", meter.BarAt(new Tick(span.End.Value - 1)).Number);
        json.WriteEndObject();
    }

    /// <summary>
    /// "address": the place as the screen writes it, «0.3–4.2», and "addressSpoken": as a screen reader says it
    /// (<see cref="BarText"/>); both null where the bars of the <paramref name="piece"/> are not known.
    /// </summary>
    public static void Address(Utf8JsonWriter json, TickSpan span, ImportedPiece? piece, Words words)
    {
        BarSpan? place = piece is null ? null : BarSpan.Of(piece.Meter, piece.End, span);
        json.WriteString("address", place is { } shown ? BarText.OnScreen(words, piece!.Meter).Span(shown) : null);
        json.WriteString("addressSpoken", place is { } said ? BarText.Spoken(words).Span(said) : null);
    }
}