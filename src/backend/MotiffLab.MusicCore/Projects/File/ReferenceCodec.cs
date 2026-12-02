using System.Text.Json;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// The recording's frame format 20 added to a Notes heard in a recording (decision record 0037): "frameReference", where its
/// bars came from when they were taken from the piece's Notes, and "frameEntered", what the player entered for the
/// recording. Both stand at the Notes entry's top level beside "transcription", the last of the fields this build knows,
/// so a build of 1.6 or 1.7, which keeps a Notes' unknown fields only there and writes them back last, keeps the frame
/// whole. The transcription itself and the scan are <see cref="OriginCodec"/>'s.
/// </summary>
internal static class ReferenceCodec
{
    private const string ReferenceField = "frameReference";

    private const string EnteredField = "frameEntered";

    /// <summary>The Notes entry's fields of the frame, for the fields the reader knows.</summary>
    internal static readonly IReadOnlyList<string> Fields = [ReferenceField, EnteredField];

    /// <summary>A transcription's frame, "frameReference" then "frameEntered", each when it has one, in a Notes entry already open.</summary>
    internal static void WriteFrame(Utf8JsonWriter json, TranscriptionOrigin? heard)
    {
        if (heard?.Bars?.Reference is { } reference)
        {
            WriteReference(json, reference);
        }

        if (heard?.Entered is { } entered)
        {
            WriteEntered(json, entered);
        }
    }

    /// <summary>
    /// "frameReference" (format 20, decision record 0037): the Notes the bars were taken from ("notes", their
    /// original's "sha256", "name" as the player knew them), the "anchors" [[tick of the Notes, microseconds], …] in the order
    /// played, each written bar's number in the Notes ("numbers": a number, [number, inserted] for «12а», null outside the
    /// Notes), "matched" in percent, and when they say something "transposed", "barsEntered", "keys", "places" (each bar's
    /// rhythm, null where it has none) and "overtones" (the ids of the grey notes). Kept rather than worked out again
    /// (0037, section 4).
    /// </summary>
    private static void WriteReference(Utf8JsonWriter json, GridReference reference)
    {
        json.WriteStartObject(ReferenceField);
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

    /// <summary>"frameEntered" (format 20, 0037 case 2): the player's "signature", "quarterNotesPerMinute" and "pickup" (16ths), each when entered.</summary>
    private static void WriteEntered(Utf8JsonWriter json, GridHint entered)
    {
        json.WriteStartObject(EnteredField);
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

    /// <summary>
    /// The transcription with the frame its Notes entry keeps (format 20); a frame on Notes not heard in a recording, or not
    /// well formed, is damage.
    /// </summary>
    internal static TranscriptionOrigin? WithFrameIn(TranscriptionOrigin? heard, JsonElement entry)
    {
        if (heard is null)
        {
            return Fields.FirstOrDefault(field => entry.TryGetProperty(field, out _)) is { } frame ? throw Damaged(frame) : null;
        }

        return heard with { Bars = WithReferenceIn(heard.Bars, entry), Entered = EnteredIn(entry) };
    }

    /// <summary>The grid with the "frameReference" its Notes entry keeps; a reference without bars, or not well formed, is damage.</summary>
    private static BarGrid? WithReferenceIn(BarGrid? bars, JsonElement entry)
    {
        if (!entry.TryGetProperty(ReferenceField, out JsonElement reference))
        {
            return bars;
        }

        Expect(reference, JsonValueKind.Object, ReferenceField);
        if (bars is null)
        {
            throw Damaged(ReferenceField);
        }

        Anchor[] anchors = [.. Elements(Property(reference, "anchors", JsonValueKind.Array), ReferenceField).Select(anchor =>
        {
            (long tick, long microseconds) = Pair(anchor, ReferenceField);
            return tick >= 0 ? new Anchor(new Tick(tick), microseconds) : throw Damaged(ReferenceField);
        })];
        GridBarNumber[] numbers = [.. Elements(Property(reference, "numbers", JsonValueKind.Array), ReferenceField).Select(BarNumberOf)];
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
                    Keys = reference.TryGetProperty("keys", out JsonElement keys) ? [.. Elements(keys, ReferenceField).Select(AssemblyCodec.ReadKeySignature)] : [],
                    Places = reference.TryGetProperty("places", out JsonElement places) ? [.. Elements(places, ReferenceField).Select(PlacesOf)] : [],
                    Overtones = reference.TryGetProperty("overtones", out JsonElement overtones) ? [.. Elements(overtones, ReferenceField).Select(id => id.ValueKind == JsonValueKind.String ? id.GetString()! : throw Damaged(ReferenceField))] : [],
                },
            };
        }
        catch (ArgumentException)
        {
            throw Damaged(ReferenceField);
        }
    }

    /// <summary>A written bar's number <see cref="WriteBarNumber"/> wrote.</summary>
    private static GridBarNumber BarNumberOf(JsonElement number) => number.ValueKind switch
    {
        JsonValueKind.Null => new GridBarNumber(null),
        JsonValueKind.Number when number.TryGetInt32(out int printed) && printed >= 0 => new GridBarNumber(printed),
        JsonValueKind.Array => Pair(number, ReferenceField) is ( >= 0 and <= int.MaxValue, >= 1 and <= int.MaxValue) and var (printed, inserted) ? new GridBarNumber((int)printed, (int)inserted) : throw Damaged(ReferenceField),
        _ => throw Damaged(ReferenceField),
    };

    /// <summary>A bar's rhythm <see cref="WritePlaces"/> wrote; null for a bar with none.</summary>
    private static BeatPlaces? PlacesOf(JsonElement bar) => bar.ValueKind == JsonValueKind.Null
        ? null
        : new BeatPlaces(Long(Expected(bar, ReferenceField), "beat"), Long(bar, "shift"),
            [.. Elements(Property(bar, "offsets", JsonValueKind.Array), ReferenceField).Select(offset => offset.ValueKind == JsonValueKind.Number && offset.TryGetInt64(out long value) ? value : throw Damaged(ReferenceField))],
            Long(bar, "shortest"));

    /// <summary>The "frameEntered" of a Notes entry, null when left out; a signature no grid offers, a tempo of 0 or less or a negative pickup is damage.</summary>
    private static GridHint? EnteredIn(JsonElement entry)
    {
        if (!entry.TryGetProperty(EnteredField, out JsonElement entered))
        {
            return null;
        }

        Expect(entered, JsonValueKind.Object, EnteredField);
        TimeSignature? signature = entered.TryGetProperty("signature", out _)
            ? OriginCodec.SignatureOf(Text(entered, "signature")) is { } read && BarGrid.Signatures.Contains(read) ? read : throw Damaged(EnteredField)
            : null;
        int? tempo = entered.TryGetProperty("quarterNotesPerMinute", out _) ? Integer(entered, "quarterNotesPerMinute") : null;
        int? pickup = entered.TryGetProperty("pickup", out _) ? Integer(entered, "pickup") : null;
        return tempo is <= 0 || pickup is < 0 ? throw Damaged(EnteredField) : new GridHint(signature, tempo) { Pickup = pickup };
    }
}