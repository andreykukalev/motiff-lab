using MotiffLab.MusicCore.Playback;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The tempo the player sets for the piece (version 0.5.4, #511 section 17, within contract 12, a call added), and the metronome's clicks over its bars.</summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// "perMinute": the piece's tempo in quarter notes a minute, 20 to 300, such as "♩ = 92" read from the printed notes;
    /// null or left out plays the piece as it states again. The project keeps it ("tempo"); the answer is "tempo" as
    /// <c>playback</c> answers it, and the next <c>playback</c> and <c>notation</c> play and mark it. On Notes open only to be
    /// shown (<see cref="CallFlags.Showing"/>, v1.7.2: a recording's notes heard over the piece) it is theirs while they are
    /// shown, as nothing of theirs is saved; the working notes keep their own.
    /// </summary>
    private string SetTempo(Request request)
    {
        int? perMinute = request.Int("perMinute");
        if (perMinute is { } given && !PlayerTempo.IsValid(given))
        {
            throw FacadeException.BadRequest($"\"perMinute\" is {PlayerTempo.Min} to {PlayerTempo.Max} quarter notes a minute, or null.");
        }

        Project = Project with { PlayerTempo = perMinute };
        Piece = Piece with { PlayerTempo = perMinute };
        // The character facts speak of the tempo.
        Selection.ForgetUnderstanding();
        PlaybackScore score = PlaybackScore.FromPiece(Piece);
        return Answer.Write(json => Answer.PlaybackTempoAnswer(json, score, Project.Scan));
    }

    /// <summary>playback.clicks: the metronome's pattern over the bars the piece plays (<see cref="ClickRequest.Piece"/>).</summary>
    private string Clicks(Request request)
    {
        PlaybackScore score = PlaybackScore.FromPiece(Piece);
        return ClickRequest.Piece(request, score.Meter, score.End);
    }
}