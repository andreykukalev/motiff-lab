using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// "ownReading" of the workspace since version 26 (decision record 0046): {"chords": [{"onset", "duration", "step" (0 for C
/// to 6 for B), "alter" (−1 to 1), "quality", "at"}], "keys": [{"from", "fifths", "mode"}], "sections": [{"onset",
/// "duration", "name" (when they gave one)}], "waiting": [{"chord", "key" or "section": as above}]}, each list in time order
/// (what waits in its own) and left out when empty, the whole left out while the musician has set none of them. One set on
/// other Notes than the working ones says where, "home": {"notes", "onset", "duration"}, and one that waits always does.
/// A chord or a key with a kind a later build added is kept whole as unknown, and so is a field of the object this build
/// does not read (0026 S6); one inside a chord, a key or a section it reads is not.
/// </summary>
internal static class OwnReadingCodec
{
    internal const string Field = "ownReading";

    private const string Chords = "chords";
    private const string Keys = "keys";
    private const string Sections = "sections";
    private const string Waiting = "waiting";
    private const string Home = "home";

    /// <summary>Where the object's unknown fields stand in <see cref="Project.UnknownFields"/>, and the prefix of its lists' unknown entities.</summary>
    private const string FieldsAt = WorkspaceCodec.WorkspacePath + "/" + Field;

    private static readonly HashSet<string> s_fields = new(StringComparer.Ordinal) { Chords, Keys, Sections, Waiting };

    private static string ListOf(string list) => $"{Field}.{list}";

    internal static void WriteOwnReading(Utf8JsonWriter json, Project project)
    {
        OwnReading own = project.OwnReading;
        IReadOnlyList<UnknownField> fields = project.UnknownFieldsAt(FieldsAt);
        List<UnknownEntity> chords = KeptUnknown(project.Unknown, ListOf(Chords), [], null, out _);
        List<UnknownEntity> keys = KeptUnknown(project.Unknown, ListOf(Keys), [], null, out _);
        List<UnknownEntity> waiting = KeptUnknown(project.Unknown, ListOf(Waiting), [], null, out _);
        if (own.IsEmpty && fields.Count == 0 && chords.Count == 0 && keys.Count == 0 && waiting.Count == 0)
        {
            return;
        }

        json.WriteStartObject(Field);
        WriteFilled(json, Chords, own.Chords, chords, chord => WriteWord(json, chord));
        WriteFilled(json, Keys, own.Keys, keys, key => WriteWord(json, key));
        WriteFilled(json, Sections, own.Sections, [], section => WriteWord(json, section));
        WriteFilled(json, Waiting, own.Waiting, waiting, word =>
        {
            json.WriteStartObject();
            json.WritePropertyName(word switch { OwnChord => "chord", OwnKey => "key", _ => "section" });
            WriteWord(json, word);
            json.WriteEndObject();
        });
        WriteUnknownFields(json, fields);
        json.WriteEndObject();
    }

    private static void WriteWord(Utf8JsonWriter json, IOwnWord word)
    {
        json.WriteStartObject();
        switch (word)
        {
            case OwnChord chord:
                SpanCodec.WriteSpan(json, chord.Span);
                json.WriteNumber("step", chord.Root.Step);
                json.WriteNumber("alter", chord.Root.Alter);
                json.WriteString("quality", chord.Quality.ToString());
                json.WriteString("at", chord.At.ToString("O", CultureInfo.InvariantCulture));
                break;
            case OwnKey key:
                json.WriteNumber("from", key.From.Value);
                json.WriteNumber("fifths", key.Key.Fifths);
                json.WriteString("mode", key.Key.Mode.ToString());
                break;
            case OwnSection section:
                SpanCodec.WriteSpan(json, section.Span);
                if (section.Name is { } name)
                {
                    json.WriteString("name", name);
                }

                break;
        }

        if (word.Home is { } home)
        {
            json.WriteStartObject(Home);
            json.WriteString("notes", home.Notes);
            SpanCodec.WriteSpan(json, home.Span);
            json.WriteEndObject();
        }

        json.WriteEndObject();
    }

    /// <summary>The list, unless there is nothing in it.</summary>
    private static void WriteFilled<T>(Utf8JsonWriter json, string name, IReadOnlyList<T> known, IReadOnlyList<UnknownEntity> unknown, Action<T> write)
    {
        if (known.Count > 0 || unknown.Count > 0)
        {
            WriteList(json, name, known, unknown, write);
        }
    }

    /// <summary>
    /// The project with the musician's reading its file keeps; none when "ownReading" is absent, as in every file before 26.
    /// A place that is no span, a root or a key that is none, or a blank name is damage.
    /// </summary>
    internal static Project WithOwnReadingIn(this Project project, JsonElement work, int version, Unknowns unknowns)
    {
        if (version < 16 || !work.TryGetProperty(Field, out JsonElement own))
        {
            return project;
        }

        Expect(own, JsonValueKind.Object, Field);
        if (unknowns.Tolerant)
        {
            KeepFields(unknowns.Fields, FieldsAt, own, s_fields);
        }

        List<T> Read<T>(string list, Func<JsonElement, T> read) =>
            own.TryGetProperty(list, out _) ? ReadList(Property(own, list, JsonValueKind.Array), ListOf(list), read, unknowns) : [];
        return project with { OwnReading = OwnReading.Of(Read(Chords, ReadChord), Read(Keys, ReadKey), Read(Sections, ReadSection)) with { Waiting = Read(Waiting, ReadWaiting) } };
    }

    private static OwnChord ReadChord(JsonElement chord)
    {
        TickSpan span = SpanCodec.ReadSpan(Expected(chord, Field), "chord");
        var root = new SpelledName(Integer(chord, "step"), Integer(chord, "alter"));
        return root is { Step: >= 0 and <= 6, Alter: >= -1 and <= 1 } ? new OwnChord(span, root, Name<ChordQuality>(chord, "quality"), JsonRead.Time(chord, "at")) { Home = ReadHome(chord) } : throw Damaged(Field);
    }

    private static OwnKey ReadKey(JsonElement key)
    {
        long from = Long(Expected(key, Field), "from");
        int fifths = Integer(key, "fifths");
        return from >= 0 && fifths is >= -7 and <= 7 ? new OwnKey(new Tick(from), new MusicalKey(fifths, Name<KeyMode>(key, "mode"))) { Home = ReadHome(key) } : throw Damaged(Field);
    }

    private static OwnSection ReadSection(JsonElement section)
    {
        TickSpan span = SpanCodec.ReadSpan(Expected(section, Field), "section");
        var read = new OwnSection(span, section.TryGetProperty("name", out _) ? Text(section, "name") : null) { Home = ReadHome(section) };
        return read.Name is not null || !section.TryGetProperty("name", out _) ? read : throw Damaged(Field);
    }

    private static OwnHome? ReadHome(JsonElement word) =>
        word.TryGetProperty(Home, out JsonElement home) ? new OwnHome(Text(Expected(home, Field), "notes"), SpanCodec.ReadSpan(home, Home)) : null;

    private static IOwnWord ReadWaiting(JsonElement waiting)
    {
        IOwnWord word = Expected(waiting, Field).TryGetProperty("chord", out JsonElement chord) ? ReadChord(chord)
            : waiting.TryGetProperty("key", out JsonElement key) ? ReadKey(key)
            : waiting.TryGetProperty("section", out JsonElement section) ? ReadSection(section)
            : throw Damaged(Field);
        return word.Home is null ? throw Damaged(Field) : word;
    }
}