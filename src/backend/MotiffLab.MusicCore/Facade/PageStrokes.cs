using System.Text.Json;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The strokes on a PDF's pages as the app sends them, for document.ink.add (<see cref="PageMarksRequest"/>).</summary>
internal static class PageStrokes
{
    /// <summary>The strokes' ids.</summary>
    public static HashSet<string> Ids(IReadOnlyList<JsonElement> strokes) =>
        [.. strokes.Select(static stroke => stroke.TryGetProperty("id", out JsonElement id) ? id.GetString() ?? "" : "")];

    /// <summary>A stroke as the app sends it: the pencil layer's shape, with "page" for the page it starts on (from 1).</summary>
    public static InkStroke Read(JsonElement stroke)
    {
        try
        {
            if (stroke.ValueKind == JsonValueKind.Object && stroke.TryGetProperty("page", out JsonElement page) && !stroke.TryGetProperty("bar", out _))
            {
                using var buffer = new MemoryStream();
                using (var json = new Utf8JsonWriter(buffer))
                {
                    json.WriteStartObject();
                    foreach (JsonProperty property in stroke.EnumerateObject())
                    {
                        if (property.Name == "page")
                        {
                            json.WritePropertyName("bar");
                            page.WriteTo(json);
                        }
                        else
                        {
                            property.WriteTo(json);
                        }
                    }

                    json.WriteEndObject();
                }

                using JsonDocument document = JsonDocument.Parse(buffer.ToArray());
                return ProjectFile.ReadStroke(document.RootElement);
            }

            return ProjectFile.ReadStroke(stroke);
        }
        catch (ProjectFileException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }
    }
}