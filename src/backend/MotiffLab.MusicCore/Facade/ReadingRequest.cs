using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Подписи опорных нот» (2.0 stage 3, brief 4.5.9; canvas B-22): reading.anchors, the reference notes of a place with
/// the name the app writes by each (<see cref="ReadingAnchors"/>), read only. Its own class keeps its types out of
/// <see cref="OpenPiece"/>'s coupling.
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
}