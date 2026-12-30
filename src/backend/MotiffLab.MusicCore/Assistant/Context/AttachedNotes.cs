using System.Text.Json;

using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// The notes of a question about several places, about one longer than <see cref="Motifs.MotifSelection.MaxBars"/> bars or about the
/// whole piece (brief 4.14.10): every note of the bars attached, none left out. Written short, a bar an item, so that a whole piece fits a turn.
/// </summary>
internal sealed class AttachedNotesPart() : ContextPart(Id, ContextLayer.Notes, ConsentItem.AttachedNotes,
    "The notes of every place the question is about, or of the whole piece, as they are now with the musician's corrections, bar by bar. \"R\" is the right hand, \"L\" the left, \"T1\" a track with no hand: its notes in the order of their addresses, so the third of bar 7's \"R\" is 7.R.3. Each is pitch@start:length, the start from the bar's and the length as shares of a whole note. \"provenance\" names what of the bar was not imported, \"handsInferred\" that the app worked out the hands. Every bar asked about is here: one that is missing has no note starting in it.")
{
    public const string Id = "attached.notes";

    protected override PartItems Of(ContextQuestion question)
    {
        if (question.Draft is not null || question.Place is not null)
        {
            return PartItems.None;
        }

        AssistantPiece piece = question.Piece;
        return new([.. piece.Notes
            .Select(note => (Note: note, At: piece.Addresses.AddressOf(note.Id)!.Value))
            .Where(note => question.Places.Count == 0 || question.Places.Any(place => note.At.Bar >= place.Bars.From && note.At.Bar <= place.Bars.To))
            .GroupBy(static note => note.At.Bar)
            .OrderBy(static bar => bar.Key)
            .Select(bar => (Action<Utf8JsonWriter>)(json => WriteBar(json, piece, bar.Key, [.. bar])))]);
    }

    /// <summary>{"bar", "R"?, "L"?, "T1"?…: ["E5@1/8:1/16", …], "provenance"?: ["detected"], "handsInferred"?}.</summary>
    private static void WriteBar(Utf8JsonWriter json, AssistantPiece piece, int bar, (Note Note, NoteAddress At)[] notes)
    {
        json.WriteStartObject();
        json.WriteNumber("bar", bar);
        foreach (IGrouping<string, (Note Note, NoteAddress At)> line in notes.GroupBy(static note => note.At.Line).OrderByDescending(static line => line.Key == "R").ThenBy(static line => line.Key, StringComparer.Ordinal))
        {
            JsonWrite.Texts(json, line.Key, [.. line.OrderBy(static note => note.At.Index)
                .Select(note => $"{note.Note.Pitch}@{NoteAddressBook.Fraction(piece.Addresses.InBar(note.Note.Span.Onset))}:{NoteAddressBook.Fraction(note.Note.Span.Duration)}")]);
        }

        string[] other = [.. notes.Select(static note => note.Note.Attribution.Provenance).Where(static provenance => provenance != Provenance.Imported)
            .Distinct().Order().Select(static provenance => ToolSchema.Camel(provenance.ToString()))];
        if (other.Length > 0)
        {
            JsonWrite.Texts(json, "provenance", other);
        }

        if (notes.Any(static note => note.Note.Hand is { Attribution.Provenance: Provenance.Inferred }))
        {
            json.WriteBoolean("handsInferred", true);
        }

        json.WriteEndObject();
    }
}