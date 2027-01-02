using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// Notes removed while the piece's PDF stays, through the facade (#1435, <see cref="NotesRemoval"/>): what would go and what
/// stays, asked before; the notes removed, among the sources; and notes read again in their place, with what of the work
/// followed the music into them.
/// </summary>
internal static class RemovedNotesRequest
{
    /// <summary>
    /// What removing the Notes "id" would do, nothing changed: {"stays": {"pages" (the PDF's, null when not known), "pageMarks"
    /// (strokes and bookmarks on its pages), "phrases", "recordings"}, "goes": {"fingers", "marginNotes", "drawn" (strokes and
    /// highlights in the notes), "corrections", "drafts": [the names of those shown no longer]}}. Refused as the removal would be.
    /// </summary>
    public static string Removing(Request request, Project project, Words words)
    {
        string id = request.Required("id");
        Project left = SourceRequest.Done(project, piece => piece.RemoveNotes(id, request.Now()));
        OtherNotes? notes = left.Sources.RemovedNotes.FirstOrDefault(removed => removed.Notes.Id == id)?.Notes;
        Marks marks = notes?.Marks ?? Marks.Empty;
        DocumentMarks pages = project.PageMarksOf(PieceOriginal.DocumentId);
        return Answer.Write(json =>
        {
            json.WriteStartObject("stays");
            Answer.OptionalNumber(json, "pages", project.DocumentPages?.Pages ?? project.FindOriginal(PieceOriginal.DocumentId)?.Pages);
            json.WriteNumber("pageMarks", pages.Ink.Count + pages.Bookmarks.Count);
            json.WriteNumber("phrases", project.Phrases.Spans.Count);
            json.WriteNumber("recordings", project.Originals.Count(static original => original.Kind == OriginalKind.Audio));
            json.WriteEndObject();
            json.WriteStartObject("goes");
            json.WriteNumber("fingers", marks.Fingering.Count);
            json.WriteNumber("marginNotes", marks.Notes.Count);
            json.WriteNumber("drawn", marks.Ink.Count + marks.Highlights.Count);
            json.WriteNumber("corrections", notes?.Edits.Edits.Count ?? 0);
            JsonWrite.Texts(json, "drafts", project.ShownDrafts().Except(left.ShownDrafts()).Select(draft => draft.NameIn(words)));
            json.WriteEndObject();
        });
    }

    /// <summary>
    /// "removedNotes" of the sources' answer: [{"id", "name", "op", "engine", "original", "at"}], the Notes removed, the latest
    /// first, each brought back by sources.notes.restore.
    /// </summary>
    public static void List(Utf8JsonWriter json, Project project)
    {
        json.WriteStartArray("removedNotes");
        foreach (RemovedNotes removed in project.Sources.RemovedNotes.OrderByDescending(static each => each.At))
        {
            NotesProvenance provenance = removed.Notes.Provenance;
            json.WriteStartObject();
            json.WriteString("id", removed.Notes.Id);
            Answer.OptionalText(json, "name", removed.Notes.Name);
            json.WriteString("op", provenance.Op);
            Answer.OptionalText(json, "engine", provenance.Engine);
            Answer.OptionalText(json, "original", provenance.Original?.Original);
            json.WriteString("at", removed.At.ToString("O", CultureInfo.InvariantCulture));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// <paramref name="read"/>, the PDF piece just recognised, with the work that waited in the notes removed before
    /// (<see cref="NotesRemoval.ReadAgain"/>) moved into its notes; itself when <paramref name="before"/> had none.
    /// </summary>
    public static NotesReadAgain ReadAgain(Project before, Project read, IdSource ids) => before.WaitedFor() is null
        ? new NotesReadAgain(read, null, null)
        : before.WithDocumentFiled().ReadAgain(read.WorkingNotes() with { Id = before.NextNotesId(ids) });

    /// <summary>
    /// "followed", left out where there was no work to follow: "moved" (how many bookmarks, phrase boundaries and ideas moved
    /// with their bars), "near" (how many were in a bar with no match, the musician's own reading counted too), "bars" (where
    /// those are now) and "text" (the toast's line, null when it says nothing).
    /// </summary>
    public static void Followed(Utf8JsonWriter json, FollowedWork? followed, Words words)
    {
        if (followed is null)
        {
            return;
        }

        json.WriteStartObject("followed");
        json.WriteNumber("moved", followed.Bookmarks + followed.Phrases + followed.Ideas);
        json.WriteNumber("near", followed.Near);
        JsonWrite.Numbers(json, "bars", followed.NearBars);
        json.WriteString("text", followed.Text(words));
        json.WriteEndObject();
    }

    /// <summary>"followed" of notes read again, and "otherBars" {"before", "now"} where they have as many bars no longer; nothing where none were removed before.</summary>
    public static void Followed(Utf8JsonWriter json, NotesReadAgain again, Words words)
    {
        Followed(json, again.Followed, words);
        if (again.Bars is var (before, now) && before != now)
        {
            json.WriteStartObject("otherBars");
            json.WriteNumber("before", before);
            json.WriteNumber("now", now);
            json.WriteEndObject();
        }
    }
}