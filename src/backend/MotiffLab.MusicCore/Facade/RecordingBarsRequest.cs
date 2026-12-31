using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The bars of a stretch of a recording read by the scan server, on the facade (brief 4.12; canvas B-154; <see cref="StretchBars"/>), on
/// piece 0: the notes heard come with the request and nothing is saved. The bars themselves are found as for a recording's Notes
/// (<see cref="RecordingFrame.Guessed"/>), so the Notes opened from the same stretch have the same ones.
/// </summary>
internal static class RecordingBarsRequest
{
    public static readonly FacadeCall<MusicCoreFacade>[] Calls = [new("recording.bars", static (_, request) => Of(request))];

    /// <summary>
    /// The notes heard as sources.notes.hear takes them ("milliseconds", "levels"?, "parts", "sentFromMs"?, "tempo"?, "entered"?); "key"?
    /// {"fifths", "mode"} the musician named; "language" and "naming"? Answers {"signature" ({"text", "inferred"}, null where no beat was
    /// found), "key" ({"fifths", "mode", "name", "inferred"}, null without notes), "bars": [{"number" (null for an upbeat or without a beat),
    /// "startMs", "endMs" (of the recording), "chord", "melody", "bass" (names, null where unclear)}]}.
    /// </summary>
    private static string Of(Request request)
    {
        PieceImportResult read = PieceImporter.Import("recording.mid", OpenPiece.JoinedParts(request));
        long from = request.Long("sentFromMs") ?? 0;
        if (from < 0)
        {
            throw FacadeException.BadRequest("\"sentFromMs\" is where the stretch sent starts in the recording file, 0 or later.");
        }

        var words = Words.For(request.Text("language"), request.Text("naming"));
        if (read.Piece is not { Midi: { } engine } heard)
        {
            return Written(from, null, null, false, [], words);
        }

        GridHint? entered = LiveTempoRequest.Entered(request);
        (BarGrid? grid, ImportedPiece piece) = RecordingFrame.Guessed(heard, entered, LiveTempoRequest.Of(request));
        long end = request.Long("milliseconds")!.Value;
        HeardKey[] notes = [.. PlayedNotes.Of(engine).Select(static note =>
            new HeardKey(note.Pitch.MidiNumber, note.Onset / 1000, (note.Onset + note.Duration) / 1000, note.Velocity))];
        MusicalKey? named = KeyOf(request);
        return Written(from, grid is null ? null : (grid.Signature.ToString(), entered?.Signature is null), named ?? MusicalKey.OfHeard(engine.Notes), named is null,
            StretchBars.Of(notes, grid is null ? null : StartsOf(piece, engine), 0, end), words);
    }

    /// <summary>When each bar of the notes written starts, in ms of the stretch.</summary>
    private static long[] StartsOf(ImportedPiece piece, MidiImport engine)
    {
        var clock = HeardClock.Of(piece, engine);
        return [.. piece.Meter.BarsBefore(piece.Notes.Max(static note => note.Span.End)).Where(static bar => !bar.IsPickup).Select(bar => clock.MillisecondsAt(bar.Span.Onset))];
    }

    private static MusicalKey? KeyOf(Request request)
    {
        if (!request.Has("key"))
        {
            return null;
        }

        Request key = request.Object("key");
        return key.Int("fifths") is >= -7 and <= 7 and var fifths
            ? new MusicalKey(fifths, key.Text("mode") == "minor" ? KeyMode.Minor : KeyMode.Major)
            : throw FacadeException.BadRequest("\"key\" is {\"fifths\" (from -7 to 7), \"mode\" (\"major\" or \"minor\")}.");
    }

    private static string Written(long from, (string Text, bool Inferred)? signature, MusicalKey? key, bool inferred, IReadOnlyList<StretchBar> bars, Words words) => Answer.Write(json =>
    {
        json.WritePropertyName("signature");
        if (signature is { } metre)
        {
            json.WriteStartObject();
            json.WriteString("text", metre.Text);
            json.WriteBoolean("inferred", metre.Inferred);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNullValue();
        }

        json.WritePropertyName("key");
        if (key is { } home)
        {
            json.WriteStartObject();
            json.WriteNumber("fifths", home.Fifths);
            json.WriteString("mode", home.Mode == KeyMode.Minor ? "minor" : "major");
            json.WriteString("name", home.NameIn(words));
            json.WriteBoolean("inferred", inferred);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNullValue();
        }

        MusicalKey spelling = key ?? MusicalKey.CMajor;
        json.WriteStartArray("bars");
        foreach (StretchBar bar in bars)
        {
            json.WriteStartObject();
            Answer.OptionalNumber(json, "number", bar.Number);
            json.WriteNumber("startMs", from + bar.StartMs);
            json.WriteNumber("endMs", from + bar.EndMs);
            json.WriteString("chord", bar.Chord?.Symbol(spelling));
            json.WriteString("melody", bar.Melody is { } melody ? spelling.Spell(melody, words) : null);
            json.WriteString("bass", bar.Bass is { } bass ? spelling.Spell(bass, words) : null);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    });
}
