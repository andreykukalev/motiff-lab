using System.Globalization;
using System.Text.Json;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.SpanCodec;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>The labels of приёмы on places in the workspace (version 25, decision record 0044).</summary>
internal static class LabelsCodec
{
    internal const string LabelsList = "labels";

    /// <summary>
    /// "labels" (version 25, decision record 0044): each label of a приём on a place, {"onset", "duration", "name", "at"},
    /// one entry to a place and name, by place; left out while there is none.
    /// </summary>
    internal static void WriteLabels(Utf8JsonWriter json, Project project)
    {
        if (project.Labels.Count == 0)
        {
            return;
        }

        json.WriteStartArray(LabelsList);
        foreach (PlaceLabel label in project.Labels)
        {
            json.WriteStartObject();
            WriteSpan(json, label.Span);
            json.WriteString("name", label.Name);
            json.WriteString("at", label.At.ToString("O", CultureInfo.InvariantCulture));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// The labels of "labels"; none when it is absent, as in every file before the labels. A span that is no span or a
    /// blank name is damage. Two entries of one place and name (in any letter case, ё as е), as a merge of two copies can
    /// leave, read as one (<see cref="PlaceLabels.Ordered"/>).
    /// </summary>
    internal static Project WithLabelsIn(this Project project, JsonElement work, int version)
    {
        if (version < 16 || !work.TryGetProperty(LabelsList, out JsonElement list))
        {
            return project;
        }

        return project with
        {
            Labels = PlaceLabels.Ordered(Elements(list, LabelsList).Select(static label =>
            {
                string name = Text(Expected(label, LabelsList), "name");
                return PlaceLabels.Clean(name) is not null ? new PlaceLabel(ReadSpan(label, "label"), name, JsonRead.Time(label, "at")) : throw Damaged(LabelsList);
            })),
        };
    }
}