using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The path memory (v1.16 plan item 4, project file 22, decision record 0040; contract 17, calls added): "path" answers the
/// places the player worked at, each named by its role in the form (<see cref="FormPlaces"/>, the one rule: the app never
/// makes up a place's name), and "path.step" keeps a door passed at a span, saved with the piece by project.save.
/// </summary>
/// <remarks>
/// Both answer {"places": [{"onset", "end", "doors" (passed, in their order: "listen", "howToPlay", "understand", "own",
/// "next"), "last", "next" (the first not passed, null when every one was), "at", "firstBar", "lastBar", "bars" («такты
/// 9–12»), "name" («Середина раздела A»; without a form, «Такты 9–12»), "nameInLine" (the name said after other words,
/// «середина раздела A»; «такты 9–12»), "short" («середина A»; without a form, «такты 9–12»)}] in time order, "latest": the
/// index of the place passed last, null for none}. "language" ("ru", "en"; the piece's when left out) names the places in it.
/// </remarks>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// "span" {onset, end} (else `badRequest`), "door" (one of the five, else `badRequest`) and "now": the door passed at the
    /// span, joining the place of that span or starting one (<see cref="PathMemory.Step"/>). Changes the project.
    /// </summary>
    private string KeepPathStep(Request request)
    {
        TickSpan span = request.Span("span") ?? throw FacadeException.BadRequest("The request needs \"span\".");
        PathDoor door = request.Enum<PathDoor>("door") ?? throw FacadeException.BadRequest("The request needs \"door\".");
        Project = Project.WithPathStep(span, door, request.Now());
        return PathAnswer(request);
    }

    private string PathAnswer(Request request)
    {
        Words words = request.Text("language") is { } language ? Words.For(language) : Words;
        IReadOnlyList<DnaSection> form = Structure.Sections;
        IReadOnlyList<PathPlace> places = Project.PathPlaces;
        PathPlace? latest = PathMemory.Latest(places);
        return Answer.Write(json =>
        {
            json.WriteStartArray("places");
            foreach (PathPlace place in places)
            {
                WritePlace(json, place, form, words);
            }

            json.WriteEndArray();
            if (latest is null)
            {
                json.WriteNull("latest");
            }
            else
            {
                json.WriteNumber("latest", places.ToList().IndexOf(latest));
            }
        });
    }

    private void WritePlace(Utf8JsonWriter json, PathPlace place, IReadOnlyList<DnaSection> form, Words words)
    {
        BarRange bars = BarRange.Of(Piece.Meter, place.Span);
        json.WriteStartObject();
        json.WriteNumber("onset", place.Span.Onset.Value);
        json.WriteNumber("end", place.Span.End.Value);
        JsonWrite.Texts(json, "doors", place.Doors.Select(static door => JsonWrite.Name(door)));
        json.WriteString("last", JsonWrite.Name(place.Last));
        if (place.Next is { } next)
        {
            json.WriteString("next", JsonWrite.Name(next));
        }
        else
        {
            json.WriteNull("next");
        }

        json.WriteString("at", place.At.ToString("O", CultureInfo.InvariantCulture));
        json.WriteNumber("firstBar", bars.FirstBar);
        json.WriteNumber("lastBar", bars.LastBar);
        string barsText = words.Bars(bars.FirstBar, bars.LastBar);
        json.WriteString("bars", barsText);
        // Without a form the place is its bars: the app never makes up a name.
        string inLine = FormPlaces.NameInLine(form, place.Span, words) is { Length: > 0 } name ? name : barsText;
        json.WriteString("name", Words.Capitalize(inLine));
        json.WriteString("nameInLine", inLine);
        json.WriteString("short", FormPlaces.Short(form, place.Span, words) is { Length: > 0 } brief ? brief : barsText);
        json.WriteEndObject();
    }
}