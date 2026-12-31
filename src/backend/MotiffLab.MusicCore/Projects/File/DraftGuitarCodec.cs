using System.Text.Json;

using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>What a guitar draft holds besides its notes, in the draft's entry of the piece file (<see cref="DraftsCodec"/>).</summary>
internal static class DraftGuitarCodec
{
    private const string What = "drafts";

    /// <summary>"guitar" of a guitar draft (version 21): the instrument, the capo, the version asked for and each note's place as the engine chose it.</summary>
    public static void Write(Utf8JsonWriter json, DraftGuitar guitar)
    {
        json.WriteStartObject("guitar");
        JsonWrite.Numbers(json, "tuning", guitar.Instrument.Strings);
        json.WriteNumber("frets", guitar.Instrument.Frets);
        json.WriteNumber("capo", guitar.Capo);
        json.WriteBoolean("capoChosen", guitar.CapoChosen);
        json.WriteString("level", JsonWrite.Name(guitar.Level));
        json.WriteString("strategy", JsonWrite.Name(guitar.Strategy));
        json.WriteStartArray("positions");
        foreach (GuitarPlace place in guitar.Positions)
        {
            json.WriteStartObject();
            json.WriteString("note", place.Note);
            json.WriteNumber("string", place.Position.String);
            json.WriteNumber("fret", place.Position.Fret);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    public static DraftGuitar Read(JsonElement guitar)
    {
        int[] tuning = [.. Elements(Property(guitar, "tuning", JsonValueKind.Array), What).Select(static pitch => pitch.ValueKind == JsonValueKind.Number && pitch.TryGetInt32(out int midi) ? midi : throw Damaged(What))];
        GuitarPlace[] positions = [.. Elements(Property(guitar, "positions", JsonValueKind.Array), What)
            .Select(static place => new GuitarPlace(Text(Expected(place, What), "note"), new FretPosition(Integer(place, "string"), Integer(place, "fret"))))];
        return new DraftGuitar(
            new GuitarInstrument(tuning, Integer(guitar, "frets")),
            Integer(guitar, "capo"),
            Boolean(guitar, "capoChosen"),
            LowerName<GuitarLevel>(guitar, "level"),
            LowerName<FingeringStrategy>(guitar, "strategy"),
            positions);
    }
}
