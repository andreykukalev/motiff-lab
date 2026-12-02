using System.Text.Json;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// How a recording's bars are worked out (version 0.5, «Темп живого исполнения», contract 12, fields added): a
/// transcription's "tempo": "live" finds the beat afresh in each section (<see cref="RecordingBars.FindLive"/>), with "starts"
/// (milliseconds of the recording where pieces begin) and a "hint" from a score of the piece ({"signature": "3/4",
/// "quarterNotesPerMinute", and since v1.8 "pickup" in 16ths}); without "tempo" the beat is found once, as before. Since
/// v1.8 (decision record 0037, case 2) also what the player entered for the recording, "entered" (<see cref="Entered"/>).
/// </summary>
internal static class LiveTempoRequest
{
    public static GridSearch? Of(Request request)
    {
        string? tempo = request.Text("tempo");
        if (tempo is null or "once")
        {
            return null;
        }

        if (tempo != "live")
        {
            throw FacadeException.BadRequest("\"tempo\" is \"live\" or \"once\".");
        }

        long[] starts = [.. request.Elements("starts").Select(start => start.ValueKind == JsonValueKind.Number && start.TryGetInt64(out long ms) && ms >= 0
            ? ms * 1000
            : throw FacadeException.BadRequest("\"starts\" are milliseconds of the recording, from 0."))];
        Request hint = request.Object("hint");
        return new GridSearch
        {
            Starts = starts,
            Hint = request.Has("hint") ? HintOf(hint) : null,
        };
    }

    /// <summary>
    /// "entered": the metre, tempo and pickup the player entered for the recording ({"signature": "3/4",
    /// "quarterNotesPerMinute", "pickup" in 16ths}, each optional), which come before the piece's Notes and the guess; null
    /// when not sent or empty.
    /// </summary>
    /// <remarks>
    /// Unlike the hint's, a tempo the player entered below 1 is a bad request: it would be kept in the project file; so is a
    /// pickup of a bar or longer (<see cref="BarOf"/>).
    /// </remarks>
    public static GridHint? Entered(Request request) =>
        request.Has("entered") && HintOf(request.Object("entered")) is { } entered && entered != new GridHint(null, null)
            ? entered.QuarterNotesPerMinute is < 1 ? throw FacadeException.BadRequest("\"quarterNotesPerMinute\" is 1 or more.")
            : entered.Pickup >= BarOf(entered.Signature) ? throw FacadeException.BadRequest($"\"pickup\" is shorter than a bar: less than {BarOf(entered.Signature)} 16ths.")
            : entered
            : null;

    /// <summary>
    /// The bar a pickup the player enters must be shorter than, in 16ths: the metre they entered's, else the longest a grid
    /// offers (v1.8 з-6; the frame call's "signatures" answer each one's "sixteenths").
    /// </summary>
    private static int BarOf(TimeSignature? signature) => (signature ?? BarGrid.Signatures.MaxBy(offered => offered.BarTicks)).BarSixteenths;

    /// <summary>
    /// {"signature", "quarterNotesPerMinute", "pickup"} as a hint; a tempo below 1 is no tempo to search by (<see cref="GridHint.Sixteenth"/>),
    /// as before v1.8, and a negative pickup a bad request.
    /// </summary>
    private static GridHint HintOf(Request hint)
    {
        int? pickup = hint.Int("pickup");
        return pickup is < 0
            ? throw FacadeException.BadRequest("\"pickup\" is 0 or more 16ths.")
            : new GridHint(SignatureOf(hint.Text("signature")), hint.Int("quarterNotesPerMinute")) { Pickup = pickup };
    }

    /// <summary>One of the bars a grid offers, written as "3/4"; null when none is sent.</summary>
    private static TimeSignature? SignatureOf(string? text) => text is null
        ? null
        : BarGrid.Signatures.Where(offered => offered.ToString() == text).Select(offered => (TimeSignature?)offered).FirstOrDefault()
            ?? throw FacadeException.BadRequest($"\"signature\" is one of {string.Join(", ", BarGrid.Signatures)}.");
}