using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>The notes of the one place asked about, or of the base of a draft's place; those of several, of a longer one and of the whole piece are <see cref="AttachedNotesPart"/>'s.</summary>
internal sealed class PlaceNotesPart() : ContextPart("place.notes", ContextLayer.Notes, ConsentItem.PlaceNotes,
    "The notes of the place the question is about, as they are now with the musician's corrections; in a draft, the notes of the place's base, in its own bars from 1. Each by its address, bar.hand.index. For several places, a place longer than 32 bars and the whole piece they are in attached.notes instead.")
{
    protected override PartItems Of(ContextQuestion question) =>
        question.Draft is { } draft ? Whole(draft.Base)
        : question.Place is { } place ? new([.. Notes(question.Piece, place.From, place.To)])
        : PartItems.None;

    /// <summary>Every note of <paramref name="piece"/>.</summary>
    internal static PartItems Whole(AssistantPiece piece) => new([.. Notes(piece, piece.FirstBar, piece.LastBar)]);

    /// <summary>The notes of the bars, in the order of their addresses.</summary>
    internal static IEnumerable<Action<Utf8JsonWriter>> Notes(AssistantPiece piece, int from, int to) =>
        ReadingTools.InOrder(piece, piece.Read(from, to)).Select(note => (Action<Utf8JsonWriter>)(json => ReadingTools.WriteNote(json, piece, note)));
}

/// <summary>The notes of the places the musician named in the question, a stretch of bars each, or only the bars where they are too long to go.</summary>
internal sealed class NamedNotesPart() : ContextPart("question.notes", ContextLayer.Notes, ConsentItem.QuestionNotes,
    "The notes of other places the musician named in the question, each stretch with its bars; bars the question is about are not repeated. \"tooLong\" with no notes: the named places are longer than 32 bars together, so their notes were not sent; tell the musician so and ask for a shorter place.")
{
    protected override PartItems Of(ContextQuestion question) => new([.. question.Named.Stretches.Select(stretch => (Action<Utf8JsonWriter>)(json =>
    {
        json.WriteStartObject();
        JsonBars.Write(json, stretch);
        if (question.Named.TooLong)
        {
            json.WriteBoolean("tooLong", true);
        }
        else
        {
            json.WriteStartArray("notes");
            foreach (Action<Utf8JsonWriter> note in PlaceNotesPart.Notes(question.Piece, stretch.First, stretch.Last))
            {
                note(json);
            }

            json.WriteEndArray();
        }

        json.WriteEndObject();
    }))]);
}

/// <summary>The notes of the take a draft's place is built from.</summary>
internal sealed class TakeNotesPart() : ContextPart("draft.notes", ContextLayer.Notes, ConsentItem.QuestionNotes,
    "In a draft: the notes of the take the musician is building the place from, in its own bars from 1.")
{
    protected override PartItems Of(ContextQuestion question) => question.Draft?.Heard is { } take ? PlaceNotesPart.Whole(take) : PartItems.None;
}

/// <summary>The meter and the key signature written at the place, or through the piece.</summary>
internal sealed class WrittenPart() : ContextPart("written", ContextLayer.Notes, ConsentItem.Facts,
    "The time signature and the key signature as the notes write them, each from its bar on: \"fifths\" is sharps, or flats below 0. With no key signature the piece states none.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        AssistantPiece piece = question.Draft?.Base ?? question.Piece;
        (Tick From, Tick End)[] stretches = [.. (question.Places.Count == 0 ? [(piece.FirstBar, piece.LastBar)] : question.Places.Select(static place => place.Bars))
            .Select(bars => (piece.Meter.GetBar(bars.Item1).Span.Onset, piece.Meter.GetBar(bars.Item2).Span.End))];
        IEnumerable<Bar> meters = stretches.SelectMany(stretch => piece.Meter.Changes.Select(static change => change.Position)
            .Where(at => at > stretch.From && at < stretch.End).Prepend(stretch.From)).Select(at => piece.Meter.BarAt(at));
        return new(
        [
            .. meters.DistinctBy(static bar => bar.Number).Select(static bar => FromBar(bar.Number, json => json.WriteString("meter", bar.Signature.ToString()))),
            .. stretches.SelectMany(stretch => Keys(piece.Piece.Keys, stretch.From, stretch.End)).DistinctBy(static key => key.At)
                .Select(key => FromBar(piece.Meter.BarAt(key.At).Number, json => json.WriteNumber("fifths", key.Fifths))),
        ]);
    }

    /// <summary>The key signature in force at <paramref name="from"/>, then the changes before <paramref name="end"/>.</summary>
    private static IEnumerable<KeySignature> Keys(IReadOnlyList<KeySignature> keys, Tick from, Tick end)
    {
        IEnumerable<KeySignature> changes = keys.Where(key => key.At > from && key.At < end);
        return KeySignature.InForce(keys, from) is { } key ? changes.Prepend(key with { At = from }) : changes;
    }
}

/// <summary>The bars whose recognised notes are still to check.</summary>
internal sealed class DoubtPart() : ContextPart("doubt", ContextLayer.Notes, ConsentItem.Facts,
    "Bars whose notes were recognised from a page or a recording and are still to check: what rests on them is less sure. In a draft none is told.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        IReadOnlyList<int> bars = question.Draft is null ? question.Piece.Doubt.Bars : [];
        int[] told = [.. bars.Where(bar => question.GivesNotesOf(bar, bar))];
        return new([.. told.Select(static bar => (Action<Utf8JsonWriter>)(json => json.WriteNumberValue(bar)))], bars.Count - told.Length);
    }
}