using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The path memory's answers (v1.16 plan item 4, project file 22, decision record 0040; contract 17): "path" and
/// "path.step" (<see cref="OpenPiece"/> calls them). Its own class beside <c>OpenPiece</c>, so the path's types stay out of
/// that one, like <see cref="DnaAnswer"/>.
/// </summary>
/// <remarks>
/// Both answer {"places": [{"onset", "end", "doors" (passed, in their order: "listen", "tryFirst" (v1.18, project file
/// 23), "howToPlay", "understand", "own", "next"), "last", "next" (<see cref="PathPlace.Next"/>: the first not passed, «Сам»
/// only on a piece where it was passed somewhere, «Послушать» passed with «Сам»; null when every one was), "at",
/// "firstBar", "lastBar", "bars" («такты 9–12»), "name" («Середина раздела A»; without a form, «Такты 9–12»),
/// "nameInLine" (the name said after other words, «середина раздела A»; «такты 9–12»), "short" («середина A»; without a form, «такты 9–12»)}] in time order, "latest": the
/// index of the place passed last, null for none, "tried": whether «Сам» was passed at some place of the piece (v1.18,
/// <see cref="PathMemory.Tried"/>, the rule "next" follows, so the app reads it rather than working it out again)}.
/// "language" ("ru", "en"; the piece's when left out) names the places in it.
/// </remarks>
internal static class PathAnswer
{
    /// <summary>
    /// "span" {onset, end} (else `badRequest`), "door" (one of the six, else `badRequest`) and "now": the project with the
    /// door passed at the span, joining the place of that span or starting one (<see cref="PathMemory.Step"/>).
    /// </summary>
    public static Project Step(Project project, Request request)
    {
        TickSpan span = request.Span("span") ?? throw FacadeException.BadRequest("The request needs \"span\".");
        PathDoor door = request.Enum<PathDoor>("door") ?? throw FacadeException.BadRequest("The request needs \"door\".");
        return project.WithPathStep(span, door, request.Now());
    }

    /// <summary>The places of <paramref name="project"/>, named by their role in <paramref name="form"/> (<see cref="FormPlaces"/>, the one rule: the app never makes up a place's name).</summary>
    /// <param name="words">The piece's words, used when the request names no "language".</param>
    public static string Places(Request request, Project project, IReadOnlyList<DnaSection> form, MeterMap meter, Words words)
    {
        Words named = request.Text("language") is { } language ? Words.For(language) : words;
        IReadOnlyList<PathPlace> places = project.PathPlaces;
        PathPlace? latest = PathMemory.Latest(places);
        bool tried = PathMemory.Tried(places);
        return Answer.Write(json =>
        {
            json.WriteStartArray("places");
            foreach (PathPlace place in places)
            {
                WritePlace(json, place, place.Next(tried), form, meter, named);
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

            json.WriteBoolean("tried", tried);
        });
    }

    private static void WritePlace(Utf8JsonWriter json, PathPlace place, PathDoor? next, IReadOnlyList<DnaSection> form, MeterMap meter, Words words)
    {
        BarRange bars = BarRange.Of(meter, place.Span);
        json.WriteStartObject();
        json.WriteNumber("onset", place.Span.Onset.Value);
        json.WriteNumber("end", place.Span.End.Value);
        JsonWrite.Texts(json, "doors", place.Doors.Select(static door => JsonWrite.Name(door)));
        json.WriteString("last", JsonWrite.Name(place.Last));
        if (next is { } door)
        {
            json.WriteString("next", JsonWrite.Name(door));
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