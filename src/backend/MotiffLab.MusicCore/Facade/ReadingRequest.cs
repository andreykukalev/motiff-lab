using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Помощь в чтении» as the facade answers it (2.0 stage 3; canvas B-22, B-107), read only: reading.anchors, the reference
/// notes of a place with the name the app writes by each (<see cref="ReadingAnchors"/>, brief 4.5.9), and understand's
/// "signs" with the bar each stands in (brief 4.5.7). Its own class keeps its types out of <see cref="OpenPiece"/>'s
/// coupling and its answers out of <see cref="Answer"/>.
/// </summary>
internal static class ReadingRequest
{
    /// <summary>
    /// {"anchors": [{"noteId", "name" (with its octave, as the roll names a note), "hand" ("right" or "left"), "reasons"
    /// (each of "first", "leap", "ledger" that holds)}], "handsInferred" (a named note's hand is the app's guess)}: the
    /// reference notes among the <paramref name="view"/>'s notes that start in <paramref name="span"/>.
    /// </summary>
    public static string Anchors(KeyView view, TickSpan span, MeterMap meter, NoteNaming naming)
    {
        Note[] chosen = [.. view.Notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)];
        Func<Note, SpelledPitch> spelled = PianoRollData.Spelled(view.Written, view.Spelling);
        IReadOnlyList<ReadingAnchor> anchors = ReadingAnchors.Of(chosen, StaffHands.Of(view.Notes), meter, spelled);
        return Answer.Write(json =>
        {
            json.WriteStartArray("anchors");
            foreach (ReadingAnchor anchor in anchors)
            {
                json.WriteStartObject();
                json.WriteString("noteId", anchor.Note.Id);
                json.WriteString("name", NoteNames.Name(spelled(anchor.Note), naming, octave: true));
                json.WriteString("hand", JsonWrite.Name(anchor.Hand));
                json.WriteStartArray("reasons");
                foreach (AnchorReason reason in anchor.Reasons)
                {
                    json.WriteStringValue(JsonWrite.Name(reason));
                }

                json.WriteEndArray();
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteBoolean("handsInferred", anchors.Any(static anchor => StaffHands.IsInferred(anchor.Note)));
        });
    }

    /// <summary>
    /// "signs": [{"kind", "text", "where", "bar"? and "tick"? (the bar it is first drawn in and where that bar starts, for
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
            json.WriteString("text", sign.Text);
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