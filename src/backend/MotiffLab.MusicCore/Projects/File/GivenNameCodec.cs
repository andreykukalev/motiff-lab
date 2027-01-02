using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>"given" of a draft (version 29, docs/project-file.md, "Version 29"): what the app named it by (<see cref="GivenName"/>).</summary>
internal static class GivenNameCodec
{
    internal const string Field = "given";

    private const string Numbered = "numbered";

    private const string Moved = "moved";

    private const string Guitar = "guitar";

    internal static void Write(Utf8JsonWriter json, GivenName? given)
    {
        switch (given)
        {
            case NumberedName numbered:
                Start(json, Numbered);
                json.WriteNumber("number", numbered.Number);
                json.WriteEndObject();
                break;
            case MovedName moved:
                Start(json, Moved);
                json.WriteNumber("semitones", moved.Semitones);
                WriteKey(json, moved.Key);
                json.WriteEndObject();
                break;
            case GuitarName guitar:
                Start(json, Guitar);
                json.WriteString("level", JsonWrite.Name(guitar.Level));
                if (guitar.Semitones is { } semitones)
                {
                    json.WriteNumber("semitones", semitones);
                }

                WriteKey(json, guitar.Key);
                json.WriteEndObject();
                break;
            case UnreadName unread:
                json.WritePropertyName(Field);
                json.WriteRawValue(unread.Json);
                break;
        }
    }

    /// <summary>What <paramref name="draft"/> was named by; null when the file says nothing. One this build cannot read is no damage: the draft has its name.</summary>
    internal static GivenName? Read(JsonElement draft)
    {
        if (!draft.TryGetProperty(Field, out JsonElement given))
        {
            return null;
        }

        try
        {
            return Text(Expected(given, Field), "kind") switch
            {
                // A field of a later build would be lost on writing: the whole is kept.
                _ when !Knows(given) => new UnreadName(given.GetRawText()),
                Numbered when Integer(given, "number") is > 0 and var number => new NumberedName(number),
                Moved => new MovedName(Semitones(given), ReadKey(given)),
                Guitar => new GuitarName(LowerName<GuitarLevel>(given, "level"), given.TryGetProperty("semitones", out _) ? Semitones(given) : null, ReadKey(given)),
                _ => new UnreadName(given.GetRawText()),
            };
        }
        catch (Exception reason) when (reason is ProjectFileException or ArgumentException)
        {
            return new UnreadName(given.GetRawText());
        }
    }

    private static bool Knows(JsonElement given) =>
        given.EnumerateObject().All(static field => field.Name is "kind" or "number" or "semitones" or "level"
            || (field.Name == "key" && field.Value.ValueKind == JsonValueKind.Object && field.Value.EnumerateObject().All(static part => part.Name is "fifths" or "mode")));

    private static void Start(Utf8JsonWriter json, string kind)
    {
        json.WriteStartObject(Field);
        json.WriteString("kind", kind);
    }

    private static void WriteKey(Utf8JsonWriter json, MusicalKey? key)
    {
        if (key is { } named)
        {
            json.WriteStartObject("key");
            json.WriteNumber("fifths", named.Fifths);
            json.WriteString("mode", JsonWrite.Name(named.Mode));
            json.WriteEndObject();
        }
    }

    /// <summary>How far a draft is moved: up to an octave either way, as the app moves one; farther, or not at all, it has no words for.</summary>
    private static int Semitones(JsonElement given) =>
        Integer(given, "semitones") is var semitones and not 0 and >= -12 and <= 12 ? semitones : throw Damaged("semitones");

    private static MusicalKey? ReadKey(JsonElement given) =>
        given.TryGetProperty("key", out JsonElement key) ? new MusicalKey(Integer(Expected(key, "key"), "fifths"), LowerName<KeyMode>(key, "mode")) : null;
}