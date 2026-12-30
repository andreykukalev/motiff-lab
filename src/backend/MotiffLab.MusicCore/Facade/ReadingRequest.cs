using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Помощь в чтении» as the facade answers it (canvas IN-28, IN-31), read only: reading.anchors, the notes of a place with
/// the name the app writes by each and which of them are reference notes (<see cref="ReadingAnchors"/>, brief 4.5.9), and understand's
/// "signs" with the bar each stands in (brief 4.5.7). Its own class keeps its types out of <see cref="OpenPiece"/>'s
/// coupling and its answers out of <see cref="Answer"/>.
/// </summary>
internal static class ReadingRequest
{
    /// <summary>
    /// {"notes": [{"id", "name" (without an octave, as <paramref name="naming"/> writes it), "anchor" (a reference note)}]}: the
    /// <paramref name="view"/>'s notes that start in <paramref name="span"/>, in time order, then by pitch.
    /// </summary>
    public static string Anchors(KeyView view, TickSpan span, MeterMap meter, NoteNaming naming)
    {
        Note[] chosen = [.. view.Notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)];
        Func<Note, SpelledPitch> spelled = PianoRollData.Spelled(view.Written, view.Spelling);
        HashSet<string> anchors = [.. ReadingAnchors.Of(chosen, StaffHands.Of(view.Notes), meter, spelled).Select(static anchor => anchor.Note.Id)];
        return Answer.Write(json =>
        {
            json.WriteStartArray("notes");
            foreach (Note note in chosen.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber))
            {
                json.WriteStartObject();
                json.WriteString("id", note.Id);
                json.WriteString("name", NoteNames.Name(spelled(note), naming, octave: false));
                json.WriteBoolean("anchor", anchors.Contains(note.Id));
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });
    }

    /// <summary>
    /// "signs": [{"kind", "name", "detail", "where", "bar"? and "tick"? (the bar it is first drawn in and where that bar starts, for
    /// the page to show it there; none for one every line starts with)}] in the order first drawn (v1.16, «Как читать эти
    /// знаки»; 2.0 «Знаки в тактах», canvas B-107).
    /// </summary>
    public static void Signs(Utf8JsonWriter json, IReadOnlyList<DrawnSign> signs, MeterMap meter)
    {
        json.WriteStartArray("signs");
        foreach (DrawnSign sign in signs)
        {
            json.WriteStartObject();
            json.WriteString("kind", sign.Kind);
            json.WriteString("name", sign.Name);
            json.WriteString("detail", sign.Detail);
            json.WriteString("where", sign.Where);
            if (sign.Bar is { } bar)
            {
                json.WriteNumber("bar", bar);
                json.WriteNumber("tick", meter.GetBar(bar).Span.Onset.Value);
            }

            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}