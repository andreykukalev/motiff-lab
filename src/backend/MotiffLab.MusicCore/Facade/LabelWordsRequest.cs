using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The words of the musician's labels on piece 0 (brief 4.11.10; decision record 0044, section 2; <see cref="LabelWords"/>,
/// docs/labels-file.md): each edit of their file, which travels as its text, and the words the library's catalogue is told
/// (<see cref="LabelsRequest"/>).
/// </summary>
internal static class LabelWordsRequest
{
    public static readonly FacadeCall<MusicCoreFacade>[] Calls =
    [
        new("library.labels.words", static (_, fields) => Edit(fields)),
    ];

    /// <summary>
    /// {"file" (the words' file as its text; left out while there is none), and "used" ([{"name", "at"}]: labels that places
    /// carry or carried), "rename" {"from", "to"} or "delete" (a name)} → {"file": the file to keep, as it came, or null for
    /// none, when nothing changes}. A file a later build saved is refused only for a change (<c>readOnly</c>).
    /// </summary>
    private static string Edit(Request fields)
    {
        string? file = fields.Text("file");
        LabelWords words = file is null ? LabelWords.None : LabelWordsFile.Read(Encoding.UTF8.GetBytes(file));
        LabelWords edited = Edited(words, fields);
        return Answer.Write(json => json.WriteString("file", edited == words ? file : Encoding.UTF8.GetString(LabelWordsFile.Save(edited))));
    }

    private static LabelWords Edited(LabelWords words, Request fields)
    {
        try
        {
            if (fields.Has("rename"))
            {
                Request rename = fields.Object("rename");
                return words.Renamed(rename.Required("from"), rename.Required("to"));
            }

            return fields.Text("delete") is { } name ? words.Deleted(name)
                : words.With(fields.Elements("used").Select(static element =>
                {
                    using Request used = Request.Of(element);
                    return new LabelWord(used.Required("name"), used.Text("at") is { } at && LabelsRequest.TimeOf(at) is { } time ? time : throw FacadeException.BadRequest("A used label is {name, at}."));
                }));
        }
        catch (ArgumentException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }
    }

    /// <summary>The words "words" sends for the catalogue; a file that cannot be read stops no list: it goes without them.</summary>
    public static LabelWords Told(Request fields)
    {
        try
        {
            return fields.Text("words") is { } file ? LabelWordsFile.Read(Encoding.UTF8.GetBytes(file)) : LabelWords.None;
        }
        catch (ProjectFileException)
        {
            return LabelWords.None;
        }
    }
}