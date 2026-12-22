using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Settings;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.AssemblyCodec;
using static MotiffLab.MusicCore.Projects.File.DraftsCodec;
using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.Legacy.EarlierFile;
using static MotiffLab.MusicCore.Projects.File.MarksCodec;
using static MotiffLab.MusicCore.Projects.File.MetadataCodec;
using static MotiffLab.MusicCore.Projects.File.PhrasesCodec;
using static MotiffLab.MusicCore.Projects.File.ProvenanceCodec;
using static MotiffLab.MusicCore.Projects.File.SpanCodec;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;
using static MotiffLab.MusicCore.Projects.File.VariationCodec;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// The workspace of version 16 (decision record 0030): the working notes' id and everything the player made on them, in
/// their ticks. A file of an earlier version keeps the same fields at its top level, so one reader takes both. Beside
/// the codecs of its parts, it holds the ideas, the piece's settings and hidden views, its place
/// in its collection ("partOf", version 0.4), whether the corrections are off ("editsOff"), the player's tempo ("tempo",
/// version 0.5) and the «Ноты крупнее» step ("largerNotes", version 19). "partOf" and "editsOff" are optional within
/// version 15: earlier builds open the file, with the corrections on, and drop them when they write it again ("partOf"
/// versions 0.2 and 0.3, "editsOff" 0.2 to 0.4).
/// </summary>
internal static class WorkspaceCodec
{
    internal static readonly HashSet<string> s_workspaceFields = new(StringComparer.Ordinal)
    {
        "working", "metadata", "partOf", "editsOff", "tempo", "largerNotes", "motifs", "variations", "observations", "phrases", "marks", "bookmarks",
        "resumePoints", "assembly", "drafts", "settings", "hiddenViews", PathList, LabelsList,
    };

    internal const string WorkspacePath = "workspace";

    /// <summary>The path memory's places (version 22, decision record 0040), and the list a place a later build wrote is kept in as unknown.</summary>
    internal const string PathList = "path";

    /// <summary>The labels of приёмы on places (version 25, decision record 0044).</summary>
    internal const string LabelsList = "labels";

    /// <summary>The fields of an idea this build reads; a file's others are kept (version 18). "anchor" is the phrase anchor of versions 18 to 24, read no more (<see cref="Legacy.PhrasesBefore25"/>).</summary>
    private static readonly HashSet<string> s_observationFields = new(StringComparer.Ordinal)
    {
        "id", "name", "factId", "note", "createdAt", "phrase", "anchor", "experiment", "variation", "notes", "provenance",
    };

    internal static void WriteWorkspace(Utf8JsonWriter json, Project project)
    {
        json.WriteStartObject(WorkspacePath);
        if (project.HasNotes)
        {
            json.WriteString("working", project.NotesId);
        }

        WriteMetadata(json, project.Metadata);
        WritePartOf(json, project.PartOf);
        WriteEditsOff(json, project);
        WritePlayerTempo(json, project);
        WriteLargerNotes(json, project);
        WriteMotifsAndVariations(json, project);
        WriteList(json, "observations", project.Observations, KeptUnknown(project.Unknown, "observations", project.Observations.Select(static observation => observation.Id), null, out _), observation => WriteObservation(json, observation, project.HasNotes ? project.NotesId : null, project.UnknownFieldsAt(FieldsPath("observations", observation.Id))));
        WritePhrases(json, project);
        WriteMarks(json, project.Marks);
        WriteBookmarks(json, project);
        WriteResumePoints(json, project);
        if (!project.Assembly.IsEmpty)
        {
            WriteAssembly(json, project.Assembly);
        }

        WriteDrafts(json, project);

        json.WriteStartObject("settings");
        foreach ((string id, string value) in project.SettingOverrides.OrderBy(pair => pair.Key, StringComparer.Ordinal))
        {
            json.WriteString(id, value);
        }

        // A setting a later build has, or a value it allows, kept as the file held it (#314), unless the player set it here since.
        WriteUnknownFields(json, [.. project.UnknownFieldsAt(ProjectFile.SettingsPath).Where(field => !project.SettingOverrides.ContainsKey(field.Name))]);
        json.WriteEndObject();
        if (project.HiddenViews.Count > 0)
        {
            JsonWrite.Texts(json, "hiddenViews", project.HiddenViews);
        }

        WritePath(json, project);
        WriteLabels(json, project);
        WriteUnknownFields(json, project.UnknownFieldsAt(WorkspacePath));
        json.WriteEndObject();
    }

    /// <summary>"editsOff": true while the corrections are off; left out otherwise.</summary>
    private static void WriteEditsOff(Utf8JsonWriter json, Project project)
    {
        if (project.EditsOff)
        {
            json.WriteBoolean("editsOff", true);
        }
    }

    /// <summary>"tempo": {"quarterNotesPerMinute": 92} once the player set the piece's tempo (version 0.5.4); left out otherwise.</summary>
    private static void WritePlayerTempo(Utf8JsonWriter json, Project project)
    {
        if (project.PlayerTempo is { } perMinute)
        {
            json.WriteStartObject("tempo");
            json.WriteNumber("quarterNotesPerMinute", perMinute);
            json.WriteEndObject();
        }
    }

    /// <summary>
    /// "largerNotes": the «Ноты крупнее» step, 1 to 10, once the player chose one (version 19); left out at 0, the A4 layout. A
    /// later version's value is written back as its file held it.
    /// </summary>
    private static void WriteLargerNotes(Utf8JsonWriter json, Project project)
    {
        if (project.UnknownFieldsAt(ProjectFile.LargerNotesPath) is { Count: > 0 } kept)
        {
            WriteUnknownFields(json, kept);
        }
        else if (project.LargerNotes > 0)
        {
            json.WriteNumber("largerNotes", project.LargerNotes);
        }
    }

    /// <summary>
    /// "path" (version 22, decision record 0040): each place the player worked at, {"onset", "duration", "doors" (each passed,
    /// in their order, lower camel case: "listen", "tryFirst" (version 23), "howToPlay", "understand", "own", "next"), "last",
    /// "at"}, in time order;
    /// a place a later build wrote with a door this build does not know written back where it stood. Left out while there is none.
    /// </summary>
    private static void WritePath(Utf8JsonWriter json, Project project)
    {
        List<UnknownEntity> unknown = KeptUnknown(project.Unknown, PathList, [], null, out _);
        if (project.PathPlaces.Count == 0 && unknown.Count == 0)
        {
            return;
        }

        WriteList(json, PathList, project.PathPlaces, unknown, place =>
        {
            json.WriteStartObject();
            WriteSpan(json, place.Span);
            JsonWrite.Texts(json, "doors", place.Doors.Select(static door => JsonWrite.Name(door)));
            json.WriteString("last", JsonWrite.Name(place.Last));
            json.WriteString("at", place.At.ToString("O", CultureInfo.InvariantCulture));
            json.WriteEndObject();
        });
    }

    /// <summary>
    /// The places of "path" (version 22); none when it is absent, as in every earlier file, and before version 16's layout. A place with no door, a door twice,
    /// a last door it did not pass or a span that is no span is damage; one with a door that is a name this build does not
    /// know (a later build's) is kept whole as unknown (0026 S6). Two on one span read as one (<see cref="PathMemory.Ordered"/>).
    /// </summary>
    private static IReadOnlyList<PathPlace> ReadPath(JsonElement work, int version, Unknowns unknowns)
    {
        if (version < 16 || !work.TryGetProperty(PathList, out JsonElement list))
        {
            return [];
        }

        Expect(list, JsonValueKind.Array, "path");
        return PathMemory.Ordered(ReadList(list, PathList, ReadPlace, unknowns));
    }

    private static PathPlace ReadPlace(JsonElement place)
    {
        Expect(place, JsonValueKind.Object, "path");
        List<PathDoor> doors = [.. Elements(Property(place, "doors", JsonValueKind.Array), "path doors").Select(static door =>
            LowerName<PathDoor>("path doors", door.ValueKind == JsonValueKind.String ? door.GetString()! : throw Damaged("path doors")))];
        PathDoor last = LowerName<PathDoor>(place, "last");
        return doors.Count > 0 && doors.Distinct().Count() == doors.Count && doors.Contains(last)
            ? new PathPlace(ReadSpan(place, "path place"), [.. doors.Order()], last, JsonRead.Time(place, "at"))
            : throw Damaged("path");
    }

    /// <summary>
    /// "labels" (version 25, decision record 0044): each label of a приём on a place, {"onset", "duration", "name", "at"},
    /// one entry to a place and name, by place; left out while there is none.
    /// </summary>
    private static void WriteLabels(Utf8JsonWriter json, Project project)
    {
        if (project.Labels.Count == 0)
        {
            return;
        }

        json.WriteStartArray(LabelsList);
        foreach (PlaceLabel label in project.Labels)
        {
            json.WriteStartObject();
            WriteSpan(json, label.Span);
            json.WriteString("name", label.Name);
            json.WriteString("at", label.At.ToString("O", CultureInfo.InvariantCulture));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// The labels of "labels"; none when it is absent, as in every file before the labels. A span that is no span or a
    /// blank name is damage. Two entries of one place and name (in any letter case, ё as е), as a merge of two copies can
    /// leave, read as one (<see cref="PlaceLabels.Ordered"/>).
    /// </summary>
    private static Project WithLabelsIn(this Project project, JsonElement work, int version)
    {
        if (version < 16 || !work.TryGetProperty(LabelsList, out JsonElement list))
        {
            return project;
        }

        return project with
        {
            Labels = PlaceLabels.Ordered(Elements(list, LabelsList).Select(static label =>
            {
                string name = Text(Expected(label, LabelsList), "name");
                return PlaceLabels.Clean(name) is not null ? new PlaceLabel(ReadSpan(label, "label"), name, JsonRead.Time(label, "at")) : throw Damaged(LabelsList);
            })),
        };
    }

    /// <summary>"partOf": {"original", "pages": [first, last]} or {"original", "ms": [from, to]}; left out for a piece of its own.</summary>
    private static void WritePartOf(Utf8JsonWriter json, PartOf? partOf)
    {
        if (partOf is null)
        {
            return;
        }

        json.WriteStartObject("partOf");
        json.WriteString("original", partOf.Original);
        if (partOf.Pages is var (first, last))
        {
            JsonWrite.Numbers(json, "pages", [first, last]);
        }

        if (partOf.Milliseconds is var (from, to))
        {
            JsonWrite.Numbers(json, "ms", [from, to]);
        }

        json.WriteEndObject();
    }

    /// <summary>
    /// An idea; with a variation, the Notes it was built on (version 16): its own, else <paramref name="working"/>; then the
    /// fields of it this build did not know (version 18).
    /// </summary>
    private static void WriteObservation(Utf8JsonWriter json, Observation observation, string? working, IReadOnlyList<UnknownField> unknown)
    {
        json.WriteStartObject();
        json.WriteString("id", observation.Id);
        json.WriteString("name", observation.Name);
        if (observation.FactId is { } factId)
        {
            json.WriteString("factId", factId);
        }

        if (observation.Note is { } note)
        {
            json.WriteString("note", note);
        }

        json.WriteString("createdAt", observation.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
        json.WriteStartObject("phrase");
        WriteRange(json, observation.Phrase.Span, observation.Phrase.Filter);
        json.WriteEndObject();
        if (observation is { ExperimentId: { } experiment, Alternative: { } alternative })
        {
            json.WriteStartObject("experiment");
            json.WriteString("id", experiment);
            json.WriteNumber("alternative", alternative);
            json.WriteEndObject();
        }

        if (observation.Variation is { } variation)
        {
            json.WriteStartObject("variation");
            WriteRange(json, variation.Passage.Span, variation.Passage.Filter);
            JsonWrite.Texts(json, "noteIds", variation.NoteIds);
            WriteChain(json, variation.Steps, variation.Pending, variation.Keep);
            WriteKey(json, variation.Key);

            json.WriteEndObject();
            if ((observation.Notes ?? working) is { } notes)
            {
                json.WriteString("notes", notes);
            }
        }

        if (observation.Provenance is { } provenance)
        {
            WriteProvenance(json, provenance);
        }

        WriteUnknownFields(json, unknown);
        json.WriteEndObject();
    }

    /// <summary>
    /// The player's work as <paramref name="work"/> holds it: the top level of a file before version 16, the workspace of a
    /// version 16 file. The project has the identity given and no notes yet; the caller adds them.
    /// </summary>
    internal static Project ReadWork(JsonElement root, JsonElement work, int version, Unknowns unknowns)
    {
        List<SavedMotif> motifs = ReadMotifs(work, version, unknowns, out List<SavedVariation> variations);
        List<Observation> observations = version >= 6
            ? ReadList(Property(work, "observations", JsonValueKind.Array), "observations", observation => ReadObservation(observation, version), unknowns, s_observationFields)
            : [];
        if (observations.Select(static observation => observation.Id).Distinct(StringComparer.Ordinal).Count() != observations.Count)
        {
            throw Damaged("observations");
        }

        List<ResumePoint> resumePoints = version >= 12
            ? ReadList(Property(work, "resumePoints", JsonValueKind.Array), "resumePoints", ReadResumePoint, unknowns, s_resumePointFields)
            : version >= 8 ? Property(work, "sessions", JsonValueKind.Array).EnumerateArray().Select(ReadSessionAsResumePoint).ToList() : [];
        if (resumePoints.Select(static point => point.Id).Distinct(StringComparer.Ordinal).Count() != resumePoints.Count)
        {
            throw Damaged("resume points");
        }

        (IReadOnlyList<BookmarkCategory> categories, IReadOnlyList<Bookmark> bookmarks) = version >= 12
            ? ReadBookmarks(Property(work, "bookmarks", JsonValueKind.Object), unknowns)
            : (BookmarkCategory.BuiltIn, []);
        return new Project(Text(root, "id"), Text(root, "fileName"), [], JsonRead.Time(root, "createdAt"), JsonRead.Time(root, "lastOpened"), motifs, variations)
        {
            Observations = observations,
            ResumePoints = resumePoints,
            Marks = version >= 12 ? ReadMarks(Property(work, "marks", JsonValueKind.Object), unknowns) : Marks.Empty,
            Categories = categories,
            Bookmarks = bookmarks,
            SettingOverrides = version >= 12 ? ReadSettings(Property(work, "settings", JsonValueKind.Object), version, unknowns) : new Dictionary<string, string>(StringComparer.Ordinal),
            Assembly = version >= 15 ? ReadAssembly(work) : PieceAssembly.Empty,
            Drafts = ReadDrafts(work, version, unknowns),
            Metadata = ReadMetadata(work),
            HiddenViews = version >= 16 && work.TryGetProperty("hiddenViews", out JsonElement hidden) ? DistinctTexts(hidden, "hiddenViews") : [],
            PathPlaces = ReadPath(work, version, unknowns),
        }.WithPartOfIn(work).WithEditsOffIn(work).WithPlayerTempoIn(work).WithLargerNotesIn(work, version, unknowns).WithPhrasesIn(work, version).WithLabelsIn(work, version);
    }

    private static Observation ReadObservation(JsonElement observation, int version)
    {
        Expect(observation, JsonValueKind.Object, "observations");
        (TickSpan phrase, SelectionFilter phraseFilter) = ReadRange(Property(observation, "phrase", JsonValueKind.Object), "observation phrase");
        (string Id, int Alternative)? experiment = null;
        if (observation.TryGetProperty("experiment", out _))
        {
            JsonElement tried = Property(observation, "experiment", JsonValueKind.Object);
            int alternative = Integer(tried, "alternative");
            experiment = alternative >= 0 ? (Text(tried, "id"), alternative) : throw Damaged("observation experiment");
        }

        KeptVariation? variation = observation.TryGetProperty("variation", out _) ? ReadKeptVariation(Property(observation, "variation", JsonValueKind.Object)) : null;
        string? note = observation.TryGetProperty("note", out _) ? Text(observation, "note") : null;
        string id = Text(observation, "id");
        string name = Text(observation, "name");
        DateTimeOffset createdAt = JsonRead.Time(observation, "createdAt");
        // Before version 12 an observation named the session it was kept in; sessions are gone, so the name is dropped.
        string? factId = version >= 12 && observation.TryGetProperty("factId", out _) ? Text(observation, "factId") : null;
        try
        {
            return Observation.Create(id, new SavedPassage(phrase, phraseFilter), variation, name, note, createdAt, experiment) with
            {
                FactId = factId,
                Notes = version >= 16 && variation is not null && observation.TryGetProperty("notes", out _) ? Text(observation, "notes") : null,
                Provenance = version >= 16 && observation.TryGetProperty("provenance", out JsonElement provenance) ? ReadProvenance(provenance) : null,
            };
        }
        catch (ArgumentException)
        {
            throw Damaged("observation");
        }
    }

    /// <summary>
    /// The piece's overrides. In a file of this layout a setting this build does not have, or a value of one it does not
    /// allow, is kept as the file held it and has no effect (0026 S6, #314); in an older file it is damage. The level a
    /// piece opened in, "phrases.granularity", is gone (version 18, the phrases spec): a file before 18 drops it.
    /// </summary>
    private static IReadOnlyDictionary<string, string> ReadSettings(JsonElement settings, int version, Unknowns unknowns)
    {
        var overrides = new Dictionary<string, string>(StringComparer.Ordinal);
        List<UnknownField> kept = [];
        foreach (JsonProperty property in settings.EnumerateObject())
        {
            if (version < 18 && property.Name == RemovedGranularity)
            {
                continue;
            }

            Setting? setting = SettingsCatalogue.Find(property.Name);
            string? value = property.Value.ValueKind == JsonValueKind.String ? property.Value.GetString() : null;
            if (setting is { Scope: SettingScope.Piece } && value is not null && setting.Allows(value))
            {
                overrides[property.Name] = value;
            }
            else if (unknowns.Tolerant && (setting is null || (setting.Scope == SettingScope.Piece && value is not null)))
            {
                kept.Add(new UnknownField(property.Name, property.Value.GetRawText()));
            }
            else
            {
                throw Damaged("settings");
            }
        }

        if (kept.Count > 0)
        {
            unknowns.Fields[ProjectFile.SettingsPath] = kept;
        }

        return overrides;
    }

    /// <summary>The piece's phrase level of versions 12 to 17 (0018 section 3), gone since the score shows phrases only (version 1.2).</summary>
    private const string RemovedGranularity = "phrases.granularity";

    /// <summary>A list of ids, such as "hiddenViews" (the views hidden from the switch) or "formerIds": distinct texts that are not blank.</summary>
    internal static List<string> DistinctTexts(JsonElement list, string what)
    {
        Expect(list, JsonValueKind.Array, what);
        List<string> ids = [.. list.EnumerateArray().Select(id => id.ValueKind == JsonValueKind.String && !string.IsNullOrWhiteSpace(id.GetString()) ? id.GetString()! : throw Damaged(what))];
        return ids.Distinct(StringComparer.Ordinal).Count() == ids.Count ? ids : throw Damaged(what);
    }

    /// <summary>The project with the place in its collection its file keeps (<see cref="ReadPartOf"/>).</summary>
    private static Project WithPartOfIn(this Project project, JsonElement root) => project with { PartOf = ReadPartOf(root) };

    /// <summary>
    /// The piece's place in its collection; none when the file has no "partOf", and none for one with neither "pages" nor
    /// "ms" (a later build's other kind of place), so the piece opens as a piece of its own.
    /// </summary>
    private static PartOf? ReadPartOf(JsonElement root)
    {
        if (!root.TryGetProperty("partOf", out JsonElement partOf))
        {
            return null;
        }

        Expect(partOf, JsonValueKind.Object, "partOf");
        string original = Text(partOf, "original");
        bool pages = partOf.TryGetProperty("pages", out JsonElement pageRange);
        bool ms = partOf.TryGetProperty("ms", out JsonElement stretch);
        try
        {
            return (pages, ms) switch
            {
                (true, false) => PartOf.OnPages(original, checked((int)Pair(pageRange).First), checked((int)Pair(pageRange).Last)),
                (false, true) => PartOf.InRecording(original, Pair(stretch).First, Pair(stretch).Last),
                (false, false) => null,
                _ => throw Damaged("partOf"),
            };
        }
        catch (Exception exception) when (exception is ArgumentException or OverflowException)
        {
            throw Damaged("partOf");
        }
    }

    /// <summary>The project with the corrections off when its file says so; "editsOff" that is not true or false is damage.</summary>
    private static Project WithEditsOffIn(this Project project, JsonElement root) =>
        !root.TryGetProperty("editsOff", out JsonElement off) ? project : off.ValueKind switch
        {
            JsonValueKind.True => project with { EditsOff = true },
            JsonValueKind.False => project,
            _ => throw Damaged("editsOff"),
        };

    /// <summary>The project with the player's tempo when its file has one; a "tempo" without a whole number from 20 to 300 is damage.</summary>
    private static Project WithPlayerTempoIn(this Project project, JsonElement root) =>
        !root.TryGetProperty("tempo", out JsonElement tempo) ? project
            : tempo.ValueKind == JsonValueKind.Object && tempo.TryGetProperty("quarterNotesPerMinute", out JsonElement value)
                && value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out int perMinute) && Playback.PlayerTempo.IsValid(perMinute)
                ? project with { PlayerTempo = perMinute }
                : throw Damaged("tempo");

    /// <summary>
    /// The project with the «Ноты крупнее» step its file keeps (version 19); none when "largerNotes" is absent, as in every
    /// earlier file. A whole number (as "tempo" reads one: 7.0 is none) outside 0 to 10 is brought into it, a later build's
    /// larger step read as the largest here; any other value is damage. In a file of a later version, opened read-only, the
    /// value is also kept as the file held it, to be written back unchanged (0026 S6), and one that is not a whole number
    /// reads as step 0.
    /// </summary>
    private static Project WithLargerNotesIn(this Project project, JsonElement root, int version, Unknowns unknowns)
    {
        if (!root.TryGetProperty("largerNotes", out JsonElement step))
        {
            return project;
        }

        int? whole = step.ValueKind == JsonValueKind.Number && step.TryGetInt32(out int value) ? value : null;
        if (version > ProjectFile.Version)
        {
            unknowns.Fields[ProjectFile.LargerNotesPath] = [new UnknownField("largerNotes", step.GetRawText())];
            return project with { LargerNotes = LargerNotes.Clamped(whole ?? 0) };
        }

        return whole is { } read ? project with { LargerNotes = LargerNotes.Clamped(read) } : throw Damaged("largerNotes");
    }
}