using System.Text.Json;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// The parts of a "transcription" format 20 added (decision record 0037): "reference", where its bars came from when they
/// were taken from the piece's Notes, and "entered", what the player entered for the recording. The rest of the
/// transcription and the scan are <see cref="OriginCodec"/>'s.
/// </summary>
internal static class ReferenceCodec
{
    /// <summary>
    /// "reference" in "transcription" (format 20, decision record 0037): the Notes the bars were taken from ("notes", their
    /// original's "sha256", "name" as the player knew them), the "anchors" [[tick of the Notes, microseconds], …] in the order
    /// played, each written bar's number in the Notes ("numbers": a number, [number, inserted] for «12а», null outside the
    /// Notes), "matched" in percent, and when they say something "transposed", "barsEntered", "keys", "places" (each bar's
    /// rhythm, null where it has none) and "overtones" (the ids of the grey notes). Kept rather than worked out again
    /// (0037, section 4).
    /// </summary>
    internal static void WriteReference(Utf8JsonWriter json, GridReference reference)
    {
        json.WriteStartObject("reference");
        if (reference.Notes is { } notes)
        {
            json.WriteString("notes", notes);
        }

        if (reference.Sha256 is { } sha256)
        {
            json.WriteString("sha256", sha256);
        }

        json.WriteString("name", reference.Source);
        json.WriteStartArray("anchors");
        foreach (Anchor anchor in reference.Anchors)
        {
            json.WriteStartArray();
            json.WriteNumberValue(anchor.Score.Value);
            json.WriteNumberValue(anchor.Microseconds);
            json.WriteEndArray();
        }

        json.WriteEndArray();
        json.WriteStartArray("numbers");
        foreach (GridBarNumber number in reference.Numbers)
        {
            WriteBarNumber(json, number);
        }

        json.WriteEndArray();
        json.WriteNumber("matched", reference.MatchedPercent);
        if (reference.Transposed != 0)
        {
            json.WriteNumber("transposed", reference.Transposed);
        }

        if (reference.BarsEntered)
        {
            json.WriteBoolean("barsEntered", true);
        }

        if (reference.Keys.Count > 0)
        {
            json.WriteStartArray("keys");
            foreach (KeySignature key in reference.Keys)
            {
                AssemblyCodec.WriteKeySignature(json, key);
            }

            json.WriteEndArray();
        }

        WritePlaces(json, reference.Places);
        JsonWrite.TextsIfAny(json, "overtones", [.. reference.Overtones]);
        json.WriteEndObject();
    }

    /// <summary>A written bar's number in the Notes: the number, [number, inserted] for a bar inserted after it, null outside the Notes.</summary>
    private static void WriteBarNumber(Utf8JsonWriter json, GridBarNumber number)
    {
        if (number.Printed is not int printed)
        {
            json.WriteNullValue();
        }
        else if (number.Inserted == 0)
        {
            json.WriteNumberValue(printed);
        }
        else
        {
            json.WriteStartArray();
            json.WriteNumberValue(printed);
            json.WriteNumberValue(number.Inserted);
            json.WriteEndArray();
        }
    }

    /// <summary>"places": each written bar's rhythm in the Notes, {"beat", "shift", "offsets", "shortest"} in ticks, null for a bar with none; left out when the frame gives none.</summary>
    private static void WritePlaces(Utf8JsonWriter json, IReadOnlyList<BeatPlaces?> places)
    {
        if (places.Count == 0)
        {
            return;
        }

        json.WriteStartArray("places");
        foreach (BeatPlaces? bar in places)
        {
            if (bar is null)
            {
                json.WriteNullValue();
                continue;
            }

            json.WriteStartObject();
            json.WriteNumber("beat", bar.Beat);
            json.WriteNumber("shift", bar.Shift);
            JsonWrite.Numbers(json, "offsets", bar.Offsets);
            json.WriteNumber("shortest", bar.Shortest);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"entered" in "transcription" (format 20, 0037 case 2): the player's "signature", "quarterNotesPerMinute" and "pickup" (16ths), each when entered.</summary>
    internal static void WriteEntered(Utf8JsonWriter json, GridHint entered)
    {
        json.WriteStartObject("entered");
        if (entered.Signature is { } signature)
        {
            json.WriteString("signature", signature.ToString());
        }

        if (entered.QuarterNotesPerMinute is int tempo)
        {
            json.WriteNumber("quarterNotesPerMinute", tempo);
        }

        if (entered.Pickup is int pickup)
        {
            json.WriteNumber("pickup", pickup);
        }

        json.WriteEndObject();
    }

    /// <summary>The grid with the "reference" its "transcription" keeps (format 20); a reference without bars, or not well formed, is damage.</summary>
    internal static BarGrid? WithReferenceIn(BarGrid? bars, JsonElement transcription)
    {
        if (!transcription.TryGetProperty("reference", out JsonElement reference))
        {
            return bars;
        }

        Expect(reference, JsonValueKind.Object, "reference");
        if (bars is null)
        {
            throw Damaged("reference");
        }

        Anchor[] anchors = [.. Elements(Property(reference, "anchors", JsonValueKind.Array), "reference").Select(anchor =>
        {
            (long tick, long microseconds) = Pair(anchor, "reference");
            return tick >= 0 ? new Anchor(new Tick(tick), microseconds) : throw Damaged("reference");
        })];
        GridBarNumber[] numbers = [.. Elements(Property(reference, "numbers", JsonValueKind.Array), "reference").Select(BarNumberOf)];
        try
        {
            return bars with
            {
                Reference = new GridReference(Text(reference, "name"), anchors, numbers)
                {
                    Notes = reference.TryGetProperty("notes", out _) ? Text(reference, "notes") : null,
                    Sha256 = reference.TryGetProperty("sha256", out _) ? Text(reference, "sha256") : null,
                    MatchedPercent = Integer(reference, "matched"),
                    Transposed = reference.TryGetProperty("transposed", out _) ? Integer(reference, "transposed") : 0,
                    BarsEntered = reference.TryGetProperty("barsEntered", out _) && Boolean(reference, "barsEntered"),
                    Keys = reference.TryGetProperty("keys", out JsonElement keys) ? [.. Elements(keys, "reference").Select(AssemblyCodec.ReadKeySignature)] : [],
                    Places = reference.TryGetProperty("places", out JsonElement places) ? [.. Elements(places, "reference").Select(PlacesOf)] : [],
                    Overtones = reference.TryGetProperty("overtones", out JsonElement overtones) ? [.. Elements(overtones, "reference").Select(id => id.ValueKind == JsonValueKind.String ? id.GetString()! : throw Damaged("reference"))] : [],
                },
            };
        }
        catch (ArgumentException)
        {
            throw Damaged("reference");
        }
    }

    /// <summary>A written bar's number <see cref="WriteBarNumber"/> wrote.</summary>
    private static GridBarNumber BarNumberOf(JsonElement number) => number.ValueKind switch
    {
        JsonValueKind.Null => new GridBarNumber(null),
        JsonValueKind.Number when number.TryGetInt32(out int printed) && printed >= 0 => new GridBarNumber(printed),
        JsonValueKind.Array => Pair(number, "reference") is ( >= 0 and <= int.MaxValue, >= 1 and <= int.MaxValue) and var (printed, inserted) ? new GridBarNumber((int)printed, (int)inserted) : throw Damaged("reference"),
        _ => throw Damaged("reference"),
    };

    /// <summary>A bar's rhythm <see cref="WritePlaces"/> wrote; null for a bar with none.</summary>
    private static BeatPlaces? PlacesOf(JsonElement bar) => bar.ValueKind == JsonValueKind.Null
        ? null
        : new BeatPlaces(Long(Expected(bar, "reference"), "beat"), Long(bar, "shift"),
            [.. Elements(Property(bar, "offsets", JsonValueKind.Array), "reference").Select(offset => offset.ValueKind == JsonValueKind.Number && offset.TryGetInt64(out long value) ? value : throw Damaged("reference"))],
            Long(bar, "shortest"));

    /// <summary>The "entered" of a "transcription" (format 20), null when left out; a signature no grid offers, a tempo of 0 or less or a negative pickup is damage.</summary>
    internal static GridHint? EnteredIn(JsonElement transcription)
    {
        if (!transcription.TryGetProperty("entered", out JsonElement entered))
        {
            return null;
        }

        Expect(entered, JsonValueKind.Object, "entered");
        TimeSignature? signature = entered.TryGetProperty("signature", out _)
            ? OriginCodec.SignatureOf(Text(entered, "signature")) is { } read && BarGrid.Signatures.Contains(read) ? read : throw Damaged("entered")
            : null;
        int? tempo = entered.TryGetProperty("quarterNotesPerMinute", out _) ? Integer(entered, "quarterNotesPerMinute") : null;
        int? pickup = entered.TryGetProperty("pickup", out _) ? Integer(entered, "pickup") : null;
        return tempo is <= 0 || pickup is < 0 ? throw Damaged("entered") : new GridHint(signature, tempo) { Pickup = pickup };
    }
}