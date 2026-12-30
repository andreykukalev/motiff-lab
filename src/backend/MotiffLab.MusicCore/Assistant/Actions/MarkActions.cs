using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The marks put at a place the musician named (decision record 0045, section 5): a label of a приём, a bookmark and a phrase boundary.
/// Only the musician marks their piece (rule 4), so a place, or a label's or a bookmark's word they did not say
/// (<see cref="MusicianSaid"/>), is refused whatever the model asks for. Nothing here takes a mark away.
/// </summary>
internal static class MarkActions
{
    /// <summary>A label's or a bookmark's name: some words, not a sentence.</summary>
    private const string NamePattern = @"^\S.{0,59}$";

    /// <summary>The place a label or a bookmark goes on (<see cref="PlaceOf"/>).</summary>
    private static (string Name, ToolSchema Schema, string Description) MarkedPlace =>
        ("place", ToolSchema.OrNull(ActionPlace.Schema), "The place; null for exactly the place the question is about.");

    internal static IEnumerable<AssistantTool> All()
    {
        yield return new AssistantTool(
            "mark.label",
            ToolKind.Mark,
            "Puts a label on a place the musician named, in the words they said. Never choose the place or the words yourself.",
            ToolSchema.Object(
                MarkedPlace,
                ("name", ToolSchema.Text(NamePattern), "The label, as the musician said it, in the form a label has: \"скачки\" for «пометь скачками».")),
            Label);
        yield return new AssistantTool(
            "mark.bookmark",
            ToolKind.Mark,
            "Puts a place the musician named in their bookmarks. Never choose the place yourself.",
            ToolSchema.Object(
                MarkedPlace,
                ("name", ToolSchema.OrNull(ToolSchema.Text(NamePattern)), "The bookmark's name, only when the musician said one, in their words; null when they did not: it goes by its bars.")),
            Bookmark);
        yield return new AssistantTool(
            "mark.boundary",
            ToolKind.Mark,
            "Sets one boundary of the musician's phrases at a bar they named: the phrase before it ends there and the next one starts. A phrase over bars 5 to 8 is two calls: before bar 5 and after bar 8. Never choose where phrases go yourself.",
            ToolSchema.Object(
                ("bar", ToolSchema.Integer(0, AssistantTools.MaxBarNumber), "The bar."),
                ("beat", ToolSchema.OrNull(ToolArguments.BeatSchema), "The beat, when the musician named one: \"3\" for 4.3, \"2½\" for 4.2½; null for the bar's own line."),
                ("side", ToolSchema.Choice("before", "after"), "Whether it stands before the bar (or the beat) or after it.")),
            Boundary);
    }

    private static ToolResult Label(AssistantPiece piece, JsonElement parameters)
    {
        (ActionPlace? place, string? refusal) = PlaceOf(piece, parameters);
        if (place is null)
        {
            return ToolResult.Refused(refusal!);
        }

        string name = PlaceLabels.Clean(parameters.GetProperty("name").GetString())!;
        IReadOnlyList<PlaceLabel> labels = piece.Project?.Labels ?? [];
        if (piece.Said.NameRefusal(name, labels, piece.Words) is { } unsaid)
        {
            return ToolResult.Refused(unsaid);
        }

        return PlaceLabels.At(labels, place.Span).Any(label => PlaceLabels.Same(label.Name, name))
            ? ToolResult.Refused(piece.Words.T($"The place has the label \"{name}\" already.", $"На этом месте уже есть метка «{name}»."))
            : ToolResult.Acting(new(json =>
            {
                place.Write(json, "place", piece);
                json.WriteString("name", name);
            }));
    }

    private static ToolResult Bookmark(AssistantPiece piece, JsonElement parameters)
    {
        (ActionPlace? place, string? refusal) = PlaceOf(piece, parameters);
        if (place is null)
        {
            return ToolResult.Refused(refusal!);
        }

        string? name = parameters.GetProperty("name").GetString();
        if (name is not null && piece.Said.NameRefusal(name, [], piece.Words) is { } unsaid)
        {
            return ToolResult.Refused(unsaid);
        }

        // The place a tap takes there, as the app's flag tells one bookmark from another.
        TickSpan Chosen(TickSpan span) => FormAnalyzer.Selectable(span, piece.Meter.BarAt(span.Onset).Number, piece.Meter);
        return (piece.Project?.Bookmarks ?? []).Any(bookmark => Chosen(bookmark.Span) == Chosen(place.Span))
            ? ToolResult.Refused(piece.Words.T("The place is in the bookmarks already.", "Это место уже в закладках."))
            : ToolResult.Acting(new(json =>
            {
                place.Write(json, "place", piece);
                if (name is not null)
                {
                    json.WriteString("name", name);
                }
            }));
    }

    /// <summary>The place a label or a bookmark goes on: the one named, or the one the question is about; or why there is none, or the musician did not name it.</summary>
    private static (ActionPlace? Place, string? Refusal) PlaceOf(AssistantPiece piece, JsonElement parameters)
    {
        JsonElement named = parameters.GetProperty("place");
        (ActionPlace? place, string? refusal) = named.ValueKind != JsonValueKind.Null
            ? ActionPlace.Of(piece, named)
            : piece.Said.Asked is [var asked]
                ? (new ActionPlace(asked, piece.OwnPhrases.Matching(asked)), null)
                : (null, piece.Words.T("The question is not about one place: ask the musician which.", "Вопрос задан не об одном месте: спросите у музыканта, о каком."));
        return place is not null && piece.Said.PlaceRefusal(piece, place) is { } unsaid ? (null, unsaid) : (place, refusal);
    }

    private static ToolResult Boundary(AssistantPiece piece, JsonElement parameters)
    {
        Words w = piece.Words;
        int number = parameters.GetProperty("bar").GetInt32();
        if (piece.OutsideRefusal(number, number) is { } outside)
        {
            return ToolResult.Refused(outside);
        }

        Bar bar = piece.Meter.GetBar(number);
        bool after = string.Equals(parameters.GetProperty("side").GetString(), "after", StringComparison.OrdinalIgnoreCase);
        Tick asked = after ? bar.Span.End : bar.Span.Onset;
        if (ToolArguments.BeatOf(parameters, "beat", number) is { } beat)
        {
            // From the position to the end of its beat, so that either side of it is an edge.
            if (new BarSpan(number, number, beat, beat with { Part = null }).Ticks(piece.Meter, bar.Span.End) is not { } named)
            {
                return ToolResult.Refused(w.T($"Bar {number} has no beat {beat.Beat}.", $"В такте {number} нет доли {beat.Beat}."));
            }

            asked = after ? named.End : named.Onset;
        }

        Tick end = piece.Piece.End;
        Tick at = asked >= end ? end : OwnPhrases.NoteFrom(piece.Notes, asked, end);
        if (at == Tick.Zero || !piece.Notes.Any(note => note.Span.Onset < at))
        {
            return ToolResult.Refused(w.T("The first phrase starts with the piece: no boundary is set there.", "Первая фраза начинается вместе с пьесой: там граница не ставится."));
        }

        if (piece.Said.BoundaryRefusal(piece, asked, at) is { } unsaid)
        {
            return ToolResult.Refused(unsaid);
        }

        return piece.OwnPhrases.Spans.Any(phrase => phrase.Onset == at || phrase.End == at)
            ? ToolResult.Refused(w.T("There is a phrase boundary there already.", "Там уже стоит граница фразы."))
            : ToolResult.Acting(new(json =>
            {
                BeatPlace position = BeatPlace.Of(piece.Meter, at);
                json.WriteNumber("at", at.Value);
                json.WriteBoolean("atEnd", at == end);
                json.WriteNumber("bar", position.Bar);
                json.WriteNumber("beat", position.Beat);
                if (position.Part is { } part)
                {
                    json.WriteString("part", $"{part.Sign}");
                }
            }));
    }
}