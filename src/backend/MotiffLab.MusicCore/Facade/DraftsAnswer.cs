using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The piece's drafts as the sources and project.drafts answer them (0034). Its own writer, out of <see cref="Answer"/>,
/// which holds enough types.
/// </summary>
internal static class DraftsAnswer
{
    /// <summary>
    /// "drafts": [{"id", "name", "caption" («из нот с PDF и записи»), "createdAt", "places", "shelf", and since version 1.1
    /// step 6 "techniques" {"taken", "total"}, the приёмы of all its places (<see cref="Draft.Tally"/>: «взято 3 приёма из
    /// 4»)}] in the order they were made, for the Sources group «Черновики» (0034, spec «Экран (iPad)»), and since version
    /// 1.2 for another piece's group on the «В черновик» sheet (project.drafts); since version 1.9 a guitar draft's "guitar"
    /// {"level", "strategy", "capo"}, left out for any other draft.
    /// </summary>
    public static void Drafts(Utf8JsonWriter json, Project project, Words words)
    {
        json.WriteStartArray("drafts");
        foreach (Draft draft in project.ShownDrafts())
        {
            json.WriteStartObject();
            json.WriteString("id", draft.Id);
            json.WriteString("name", draft.NameIn(words));
            json.WriteString("caption", DraftLabels.Caption(draft, words));
            json.WriteString("createdAt", draft.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
            json.WriteNumber("places", draft.Places.Count);
            json.WriteNumber("shelf", draft.Shelf.Count);
            (int taken, int total) = draft.Tally();
            json.WriteStartObject("techniques");
            json.WriteNumber("taken", taken);
            json.WriteNumber("total", total);
            json.WriteEndObject();
            if (draft.Guitar is { } guitar)
            {
                // A guitar draft (version 1.9): the version it keeps, for its mark in Sources and the library.
                json.WriteStartObject("guitar");
                json.WriteString("level", JsonWrite.Name(guitar.Level));
                json.WriteString("strategy", JsonWrite.Name(guitar.Strategy));
                json.WriteNumber("capo", guitar.Capo);
                json.WriteEndObject();
            }

            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}