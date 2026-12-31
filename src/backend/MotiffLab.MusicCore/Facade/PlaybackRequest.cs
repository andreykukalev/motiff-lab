using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The playback call's request and answer (<see cref="OpenPiece"/> chooses the notes that play, which only it holds):
/// which hand sounds alone, whether what plays is pedalled as the piece is, and the answer written.
/// </summary>
internal static class PlaybackRequest
{
    /// <summary>"hands": the hand that sounds alone; none for "both" or without it.</summary>
    public static Hand? HandAlone(Request request) => request.Text("hands") switch
    {
        null or "both" => null,
        "right" => Hand.Right,
        "left" => Hand.Left,
        _ => throw FacadeException.BadRequest("\"hands\" is \"both\", \"right\" or \"left\"."),
    };

    /// <summary>
    /// The piece's playback score, with <paramref name="notes"/> in place of its own where there are any: they hold the
    /// piece's pedal but as the guitar version, the rhythm without pitch, the chords' round or «Сыграть сразу», which have none. The answer
    /// says which hands the piece's notes carry and whether any was inferred (<paramref name="hands"/>, "hands"), and what they were read from (<paramref name="scan"/>).
    /// </summary>
    public static string Write(Request request, ImportedPiece piece, IEnumerable<Note>? notes, PlaybackHands hands, ScanOrigin? scan)
    {
        PlaybackScore score = PlaybackScore.FromPiece(piece);
        if (notes is not null)
        {
            score = score.WithNotes(notes, pedalled: request.Text("of") is not ("guitar" or "rhythm" or "chords" or "now"));
        }

        return Answer.Write(json =>
        {
            Answer.Playback(json, score, scan);
            Answer.Hands(json, hands);
        });
    }
}