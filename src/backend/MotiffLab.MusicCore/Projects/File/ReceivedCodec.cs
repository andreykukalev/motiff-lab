using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.MarksCodec;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// "received" of the workspace (version 29, docs/project-file.md, "Version 29"): what other musicians marked, each layer with
/// its marks, phrases, bookmarks and the marks on the PDFs' pages in the shapes the musician's own have. A layer with a value
/// this build does not know, at any depth, is kept whole as an unknown entity, as a draft is.
/// </summary>
internal static class ReceivedCodec
{
    internal const string ReceivedList = "received";

    private static readonly HashSet<string> s_fields = new(StringComparer.Ordinal) { "id", "signature", "at", "notes", "marks", "phrases", "bookmarks", "pages" };

    /// <summary>Where the layers of a later build's file are kept whole, as the file held them: this build reads them to show them, and writes them back as they came.</summary>
    private const string Kept = "workspace/received";

    internal static void WriteReceived(Utf8JsonWriter json, Project project)
    {
        if (project.IsReadOnly && project.UnknownFieldsAt(Kept) is { Count: > 0 } kept)
        {
            UnknownEntities.WriteUnknownFields(json, kept);
            return;
        }

        List<UnknownEntity> unknown = UnknownEntities.KeptUnknown(project.Unknown, ReceivedList, project.Received.Select(static layer => layer.Id), null, out _);
        if (project.Received.Count > 0 || unknown.Count > 0)
        {
            UnknownEntities.WriteList(json, ReceivedList, project.Received, unknown, layer => WriteLayer(json, layer, project.UnknownFieldsAt(UnknownEntities.FieldsPath(ReceivedList, layer.Id))));
        }
    }

    /// <summary>With the layers of its workspace; as it is when that has no "received".</summary>
    internal static Project WithReceivedIn(this Project project, JsonElement work, int version, UnknownEntities.Unknowns unknowns)
    {
        if (!work.TryGetProperty(ReceivedList, out JsonElement received))
        {
            return project;
        }

        if (version > ProjectFile.Newest)
        {
            unknowns.Fields[Kept] = [new UnknownField(ReceivedList, received.GetRawText())];
        }

        List<ReceivedMarks> read = UnknownEntities.ReadList(Property(work, ReceivedList, JsonValueKind.Array), ReceivedList, ReadLayer, unknowns, s_fields);
        return read.DistinctBy(static layer => layer.Id).Count() == read.Count ? project with { Received = read } : throw Damaged(ReceivedList);
    }

    private static void WriteLayer(Utf8JsonWriter json, ReceivedMarks layer, IReadOnlyList<UnknownField> unknown)
    {
        json.WriteStartObject();
        json.WriteString("id", layer.Id);
        if (layer.Signature is { } signature)
        {
            json.WriteString("signature", signature);
        }

        json.WriteString("at", layer.At.ToString("O", CultureInfo.InvariantCulture));
        if (layer.Notes is { } notes)
        {
            json.WriteString("notes", notes);
        }

        WriteMarks(json, layer.Marks);
        PhrasesCodec.Write(json, layer.Phrases);
        WriteBookmarks(json, layer.Categories, layer.Bookmarks, [], static _ => []);
        json.WriteStartArray("pages");
        foreach ((string original, DocumentMarks marks) in layer.Pages.OrderBy(static pages => pages.Key, StringComparer.Ordinal))
        {
            json.WriteStartObject();
            json.WriteString("original", original);
            WriteDocumentMarks(json, "marks", marks);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        UnknownEntities.WriteUnknownFields(json, unknown);
        json.WriteEndObject();
    }

    private static ReceivedMarks ReadLayer(JsonElement layer)
    {
        Expect(layer, JsonValueKind.Object, ReceivedList);
        // Inside a layer nothing is kept apart: an unknown value keeps the whole layer unknown.
        var unknowns = new UnknownEntities.Unknowns(tolerant: false);
        (IReadOnlyList<BookmarkCategory> categories, IReadOnlyList<Bookmark> bookmarks) = ReadBookmarks(Property(layer, "bookmarks", JsonValueKind.Object), unknowns);
        Dictionary<string, DocumentMarks> pages = new(StringComparer.Ordinal);
        foreach (JsonElement each in Elements(Property(layer, "pages", JsonValueKind.Array), ReceivedList))
        {
            if (!pages.TryAdd(Text(Expected(each, ReceivedList), "original"), ReadDocumentMarks(Property(each, "marks", JsonValueKind.Object), unknowns)))
            {
                throw Damaged(ReceivedList);
            }
        }

        return new ReceivedMarks(Text(layer, "id"), OptionalText(layer, "signature"), JsonRead.Time(layer, "at"), OptionalText(layer, "notes"))
        {
            Marks = ReadMarks(Property(layer, "marks", JsonValueKind.Object), unknowns),
            Phrases = PhrasesCodec.Read(Property(layer, "phrases", JsonValueKind.Object)),
            Categories = categories,
            Bookmarks = bookmarks,
            Pages = pages,
        };
    }
}