using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The musician's own observations about music on piece 0 (brief 4.14.9; decision record 0045, section 7;
/// <see cref="OwnObservations"/>, docs/observations-file.md): read and each edit, with no AI. Their file travels as its text
/// in "file", as the playlists' does (<see cref="PlaylistsRequest"/>); no "file" is no observations yet. Each answer is
/// {"file": the file to keep, "readOnly", "observations": [{"id", "text", "createdAt", "updatedAt"}], the latest written
/// first}; an edit of observations a later build saved answers <c>readOnly</c>, one naming an observation there is not
/// <c>notFound</c>, and words that are none <c>badRequest</c>.
/// </summary>
internal static class ObservationsRequest
{
    public static readonly FacadeCall<MusicCoreFacade>[] Calls =
    [
        new("observations", static (_, fields) => Answered(In(fields), saved: false)),
        new("observations.add", static (facade, fields) => Add(fields, facade.Ids)),
        new("observations.edit", static (_, fields) => Edit(fields)),
        new("observations.delete", static (_, fields) => Delete(fields)),
        new("observations.restore", static (_, fields) => Restore(fields)),
    ];

    /// <summary>{"file"?, "text", "now"?} → also "id", the new observation's.</summary>
    private static string Add(Request fields, Projects.IdSource ids)
    {
        (OwnObservations observations, string id) = In(fields).Added(fields.Required("text"), fields.Now(), ids);
        return Answered(observations, saved: true, json => json.WriteString("id", id));
    }

    /// <summary>{"file", "id", "text", "now"?}: the observation in other words.</summary>
    private static string Edit(Request fields)
    {
        OwnObservations observations = In(fields);
        return Answered(observations.Edited(Named(observations, fields).Id, fields.Required("text"), fields.Now()), saved: true);
    }

    /// <summary>{"file", "id"} → also "removed", the observation as the file held it, which observations.restore puts back.</summary>
    private static string Delete(Request fields)
    {
        OwnObservations observations = In(fields);
        OwnObservation removed = Named(observations, fields);
        return Answered(observations.Deleted(removed.Id), saved: true, json =>
        {
            json.WritePropertyName("removed");
            ObservationsFile.WriteEntry(json, removed);
        });
    }

    /// <summary>{"file"?, "observation": a "removed"}: put back as it was; one that is there changes nothing.</summary>
    private static string Restore(Request fields) =>
        fields.Element("observation") is { ValueKind: JsonValueKind.Object } observation
            ? Answered(In(fields).Restored(ObservationsFile.ReadEntry(observation)), saved: true)
            : throw FacadeException.BadRequest("\"observation\" must be an object.");

    /// <summary>
    /// The observations a question's context tells: "observations", their file's text, or none. A file that cannot be read
    /// stops no question: it goes without them.
    /// </summary>
    internal static OwnObservations Told(Request question)
    {
        try
        {
            return In(question, "observations");
        }
        catch (ProjectFileException)
        {
            return OwnObservations.None;
        }
    }

    /// <summary>The observations and the file to keep: saved (refused when read-only) after an edit, written as they came when only read.</summary>
    private static string Answered(OwnObservations observations, bool saved, Action<Utf8JsonWriter>? more = null)
    {
        string file = Encoding.UTF8.GetString(saved ? ObservationsFile.Save(observations) : ObservationsFile.Write(observations));
        return Answer.Write(json =>
        {
            json.WriteString("file", file);
            json.WriteBoolean("readOnly", observations.IsReadOnly);
            json.WriteStartArray("observations");
            foreach (OwnObservation observation in observations.Latest)
            {
                ObservationsFile.WriteEntry(json, observation with { Unknown = [] });
            }

            json.WriteEndArray();
            more?.Invoke(json);
        });
    }

    private static OwnObservations In(Request fields, string name = "file") => fields.Text(name) is { } file ? ObservationsFile.Read(Encoding.UTF8.GetBytes(file)) : OwnObservations.None;

    private static OwnObservation Named(OwnObservations observations, Request fields)
    {
        string id = fields.Required("id");
        return observations.Find(id) ?? throw new FacadeException("notFound", $"There is no observation \"{id}\".");
    }
}