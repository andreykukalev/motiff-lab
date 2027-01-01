using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File;
using MotiffLab.MusicCore.Projects.File.Legacy;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.Legacy.EarlierFile;
using static MotiffLab.MusicCore.Projects.File.NotesCodec;
using static MotiffLab.MusicCore.Projects.File.OriginalsCodec;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;
using static MotiffLab.MusicCore.Projects.File.WorkspaceCodec;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The project file: one JSON document that holds a project, used both for autosave on the device
/// and for export and re-import as a backup (S1-P1, AC-S1-20).
/// </summary>
/// <remarks>
/// Written by hand rather than by reflection, so the layout is fixed and the same project always
/// gives the same bytes. Enums are written by name. Reading checks every field and throws
/// <see cref="ProjectFileException"/> with a plain reason; it never half-reads a project. The one exception is the
/// tolerant reader (decision record 0026, S6): in a file of this version, an entity of a list that holds a value a later
/// build added to an enum is kept whole as an <see cref="UnknownEntity"/> and written back unchanged where it stood
/// (docs/project-file.md, "Unknown values").
/// <para>
/// This class holds the document's top level and the version switch; each part of the file has its codec in
/// <c>Projects.File</c> (the originals, the Notes, the workspace, the marks, the variations, ...) and
/// <c>Projects.File.Legacy</c> reads the versions before 16. Nothing outside <c>Projects</c> uses them: the facade reads
/// and writes a stroke, the fingering and a variation step in the file's shape through this class.
/// </para>
/// </remarks>
public static class ProjectFile
{
    public const string FormatName = "motiff-lab-project";

    /// <summary>
    /// 28 (version 1.32, decision record 0048) keeps where each of the musician's phrases starts and ends in
    /// "workspace"."phrases"."spans", in the place of "ends", so a phrase may lie anywhere; a resume point's exact tempo,
    /// "tempoShare", in the place of "tempoPercent"; and "workspace"."tries", the trials left standing in the piece, which a
    /// build before 1.35 keeps whole. A file of 27 or earlier is converted on reading (its phrases in a row from the piece's
    /// start), and the device keeps a copy of the file it was before it is first written so. A build of 1.31 opens a file of
    /// 28 read-only; an earlier one would read its phrases as damage, so "minReader" is 28 and it refuses the file;
    /// 27 (version 1.28, decision record 0047) keeps the lines and pages the notes stand on in each Notes' "layout": the choice
    /// of lines, the lines and pages written down for each choice by tick, how wide the bars are and the size of the printed
    /// notes; a file of 26 or earlier has none, and a build of 1.25 to 1.27 opens a file of 27 read-only ("minReader" stays
    /// 25), keeping it as an unknown field of the Notes, written back as it came (checked with 1.27's music-core,
    /// <c>Golden/README.md</c>);
    /// 26 (version 2.0 stage 4, decision record 0046) keeps the musician's own reading in "workspace"."ownReading": the chords
    /// they set on places, the keys they named and the sections they marked; a file of 25 or earlier has none, and a build of
    /// 1.24 opens a file of 26 read-only ("minReader" stays 25), keeping it as an unknown field of the workspace, written back
    /// as it came (checked with 1.24's music-core, <c>Golden/README.md</c>);
    /// 25 (version 2.0, decision record 0043) keeps the musician's own phrases and their parts in "workspace"."phrases"
    /// ({ends, cuts, names, partNames}, "remembered") in place of the changes to the phrases the app found, which are gone
    /// with the phrase anchors ("anchors" there, "anchor" on an idea and a resume point); a file of 24 or earlier is
    /// converted on reading (the boundaries the musician set or moved become their phrases, the found ones go) and what it
    /// held is kept in "before25" for a way back (<c>Projects.File.Legacy.PhrasesBefore25</c>). "phrases" has another shape,
    /// which an earlier build would refuse as damage or write back wrongly, so "minReader" is 25: a build of 1.6 to 1.19
    /// refuses a file of 25 rather than open it;
    /// 24 (version 2.0 stage 2, decision record 0042) keeps what the musician made on a recording, in its original's entry:
    /// "segments" (the saved segments and the marks at a point, one list) and "sound" (speed, pause between laps, semitones,
    /// cents); a file of 23 or earlier has neither, and a build of 1.6 to 1.19 opens a file of 24 read-only ("minReader"
    /// stays 18), keeping both as unknown fields of the original, written back as they came (checked with 1.19's
    /// music-core, <c>Golden/README.md</c>);
    /// 23 (version 1.18, decision record 0040 amended) adds the door «Сам» to the path memory ("tryFirst" among a place's
    /// "doors" and as its "last"): a file of 22 or earlier has none, and a build of 1.6 to 1.17 opens a file of 23 read-only
    /// ("minReader" stays 18), keeping a place with that door whole as an unknown one of "path", written back as it came
    /// (checked with 1.17's music-core, <c>Golden/README.md</c>);
    /// 22 (version 1.16, decision record 0040) keeps the path memory: the doors passed at each place the player worked
    /// ("workspace"."path": each place's span, the doors passed, the last and when); a file of 21 or earlier has none, and a
    /// build of 1.6 to 1.15 opens a file of 22 read-only ("minReader" stays 18), keeping "path" as an unknown field of the
    /// workspace, written back as it came;
    /// 21 (version 1.9, decision record 0038, section 8) keeps a guitar draft: a draft with "guitar" (the instrument, the
    /// capo, the level and fingering asked for, each note's string and fret as the engine chose them) and the player's
    /// «другая струна» as steps of its journal (kind "string"); a file of 20 or earlier has none, and a build of 1.6 to 1.8
    /// opens a file of 21 read-only ("minReader" stays 18), shows a guitar draft as a draft of its notes, keeps "guitar" as
    /// its unknown field and a draft with a "string" step whole as an unknown one;
    /// 20 (version 1.8, decision record 0037) keeps where a recording's bars came from when they were taken from the piece's
    /// Notes ("frameReference" on the Notes entry: the Notes, their original's fingerprint, the anchors, the bar numbers and
    /// rhythm, the grey notes) and the metre, tempo and pickup the player entered ("frameEntered"), and its Check flags may
    /// name the seams of that frame (<c>CheckReason.ReferenceLeft</c>, <c>ReferenceBack</c>, <c>ReferenceJump</c>); a file
    /// of 19 or earlier has none, and a build of 1.6 or 1.7 opens a file of 20 read-only ("minReader" stays 18), keeps the
    /// frame whole as the Notes' unknown fields, keeps a seam flag on the working notes whole and hides other recording
    /// Notes that carry one, their entry kept as unknown;
    /// 19 (version 1.7, the score-reading spec 4.3) keeps the piece's «Ноты крупнее» step ("workspace"."largerNotes"); a
    /// file of 18 or earlier has none, and a build of 1.6 opens a file of 19 read-only ("minReader" stays 18);
    /// 18 (version 1.6, 0026 S6) writes "minReader", keeps the fields it does not know in every entity of the workspace's
    /// lists, an unknown per-piece setting and a variation of an unknown operation (written back unchanged), drops the
    /// piece's level "phrases.granularity" (the phrases spec, v1.2) and keeps which pages of a scanned PDF no engine read
    /// ("scan"."unread" and "read"); a file of a later version opens read-only when its "minReader" lets this build read it;
    /// 17 lets a piece with no notes be only its recording, kept on the device (version 1.1, finding 29; a file of an
    /// earlier version with no notes and no PDF stays damaged), and adds the piece's drafts (0034, the drafts step);
    /// 16 lays the file out in the three layers of decision record 0030: the originals (with the PDF's bytes and page marks,
    /// and the tombstones of removed ones), the Notes (each with its provenance, music, corrections and Check flags, and the
    /// compared ones with their comparison) and the workspace (the working notes and the player's work), keeping the fields
    /// it does not know; every earlier file is converted on reading (docs/project-file.md, "Opening an older file");
    /// within 15, "metadata" keeps the piece's title, composer and tags as the player set them in the library (version
    /// 0.2); a file without it has none, and a build before it drops the field when it writes the file again;
    /// 15 adds the assembly of the player's own version from the piece's sources: its journal, the notes applied and
    /// the notes before the assembly (0024);
    /// 14 lets a correction add a note, with its track and hand (testing item 15);
    /// 12 keeps what the redesign keeps with the piece (0018): the marks (ink, margin notes, highlights, fingering), the
    /// bookmarks and their categories, the resume points that replace the sessions, the Check flags, the piece's settings
    /// overrides and the fact each idea came from;
    /// 11 adds the beats of a transcription's tempo, which follows the playing, and how many 16ths each is written as (0016);
    /// 10 adds the bars and tempo worked out for a transcription (0016);
    /// 9 marks a project heard in an audio or video recording by transcription (0014);
    /// 8 adds the player's work sessions and marks each observation with the session it was kept in (0012);
    /// 7 marks a project read from a photo or PDF, with the bars the player checked (0011);
    /// 6 adds the player's observations of phrases (#78); 5 the player's phrase boundaries;
    /// 4 saves the melody operations (V4, V9, V10), Accompaniment pattern (V2), Articulation (V13)
    /// and each step's scope; 3 adds
    /// the edit log of note corrections; 2 saves each variation as a chain of steps. Files of earlier
    /// versions still open: before 13 there are no performances, before 12 there are no marks, bookmarks or overrides, the sessions open as resume points named by
    /// their task, the ideas lose their session, and the Check flags are worked out when the project opens, resolved where
    /// the player confirmed a scanned bar; the bars of version 10 keep one tempo, versions before 10 keep a transcription's bars as the engine wrote them, versions before 9 were never transcribed, versions before 8 have no sessions, versions before 7 were never scanned, versions before 6 have no observations, steps of versions before 4
    /// change the whole selection, versions 1 and 2 have no corrections, and version 1 holds one
    /// step per variation.
    /// </summary>
    public const int Version = 28;

    /// <summary>
    /// The newest version this build reads whole and writes: 29 (decision record 0051) only for a piece that holds what it adds,
    /// someone else's marks as a layer of their own ("workspace"."received") or what the app named a draft by ("given" of a
    /// draft). Any other piece stays a file of <see cref="Version"/>, which the builds before go on changing; they open one of
    /// 29 read-only ("minReader" stays 28), without that layer, and write it back as it came.
    /// </summary>
    public const int Newest = 29;

    /// <summary>
    /// The oldest build version that reads a file this build writes (0026 S6, "minReader"): the first with the tolerant reader
    /// that opens a later version read-only. A later build writes a larger one when its file changes what an older reader
    /// would show or save; a build below a file's "minReader" refuses it. 25 since the musician's own phrases took the place
    /// of the found ones in "phrases" (decision record 0043), 28 since each phrase says where it starts and ends (0048); it was 18 from version 18 to 24.
    /// </summary>
    public const int MinReader = 28;

    /// <summary>
    /// The newest version whose shape this build reads, always read-only above <see cref="Newest"/>: one build learns to
    /// read a shape before the next begins to write it, as 1.31 did version 28. A later version still is read when its
    /// "minReader" is this or lower.
    /// </summary>
    public const int Readable = Newest;

    /// <summary>The first version whose phrases may leave music between them ("spans").</summary>
    internal const int PhrasesWithGaps = 28;

    /// <summary>The first version whose resume points keep their exact tempo ("tempoShare").</summary>
    internal const int ExactTempo = 28;

    /// <summary>The first version whose files carry "minReader" (#315).</summary>
    private const int FirstWithMinReader = 18;

    /// <summary>The first version laid out in the three layers of decision record 0030; every later one keeps the layout.</summary>
    private const int LayersVersion = 16;

    /// <summary>The extension an exported project gets.</summary>
    public const string Extension = ".motiff.json";

    /// <summary>Where the unknown fields of a Notes stand in <see cref="Project.UnknownFields"/>: this and the Notes' id.</summary>
    internal const string NotesPath = "notes/";

    /// <summary>Where the piece's settings this build does not have stand in <see cref="Project.UnknownFields"/> (version 18).</summary>
    internal const string SettingsPath = "workspace/settings";

    /// <summary>
    /// Where a later version's «Ноты крупнее» step stands in <see cref="Project.UnknownFields"/> as its file held it (version
    /// 19): written back in its place, never clamped, until the piece's lines are written down here (<see cref="LargerNotes.WithoutLargerNotes"/>).
    /// </summary>
    internal const string LargerNotesPath = "workspace/largerNotes";

    /// <summary>
    /// Where the phrases of a file of a later version stand in <see cref="Project.UnknownFields"/> as the file held them: this
    /// build shows them (<see cref="OwnPhrases.Spans"/>) and writes them back in their place.
    /// </summary>
    internal const string PhrasesPath = "workspace/phrases";

    /// <summary>
    /// Where a recording's "segments" and "sound" stand in <see cref="Project.UnknownFields"/> as a later version's file held
    /// them (version 24): this and the original's id; written back in their place until the player changes them here
    /// (<see cref="RecordingWorks.WithRecording"/>).
    /// </summary>
    internal const string RecordingsPath = "originals.recording/";

    /// <summary>The top-level fields of a file of <see cref="Version"/>; any other is a later build's, kept as it came (0026 S6).</summary>
    internal static IReadOnlySet<string> RootFields { get; } = new HashSet<string>(StringComparer.Ordinal) { "format", "version", "minReader", "id", "formerIds", "fileName", "createdAt", "lastOpened", OriginalsList, NotesList, WorkspacePath };

    /// <summary>
    /// The project as a file of <see cref="Version"/>, or of <see cref="Newest"/> (<see cref="FileVersion.Of"/>), in the layers
    /// of decision record 0030: its originals, its Notes and its workspace, each with the fields this build did not know when it read them (0026 S6). The same project always
    /// gives the same bytes. A project read from a later version keeps its "version" and "minReader", the larger of its
    /// own and this build's (S6), so it reads back read-only; such a file is only written to be read again here, never to
    /// be kept (<see cref="Save"/>).
    /// </summary>
    public static byte[] Write(Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        project = project.AsFiled();
        (int version, int minReader) = FileVersion.Written(project);

        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer, new JsonWriterOptions { Indented = true }))
        {
            json.WriteStartObject();
            json.WriteString("format", FormatName);
            json.WriteNumber("version", version);
            json.WriteNumber("minReader", minReader);
            json.WriteString("id", project.Id);
            JsonWrite.TextsIfAny(json, "formerIds", project.FormerIds);
            json.WriteString("fileName", project.FileName);
            json.WriteString("createdAt", project.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
            json.WriteString("lastOpened", project.LastOpened.ToString("O", CultureInfo.InvariantCulture));
            WriteOriginalsLayer(json, project);
            WriteNotesLayer(json, project);
            WriteWorkspace(json, project);
            WriteUnknownFields(json, project.UnknownFieldsAt(""));
            json.WriteEndObject();
        }

        return buffer.ToArray();
    }

    /// <summary>
    /// The file a project is kept in, on the device or online, as <see cref="Write"/> writes it; a project read from a later
    /// version (<see cref="Project.Newer"/>) is never kept (0026 S6, #315): this build would drop or misread what it does
    /// not know.
    /// </summary>
    /// <exception cref="ProjectFileException">The project is read-only (<see cref="ProjectFileException.ReadOnly"/>).</exception>
    public static byte[] Save(Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        return project.Newer is null ? Write(project) : throw SavedByLaterBuild();
    }

    /// <summary>Why a project a later build saved is neither kept nor changed here, and what the musician can do.</summary>
    internal static ProjectFileException SavedByLaterBuild() => new("This project was saved by a newer version of Motiff Lab: it opens read-only here and is not saved. Update the app to work on it.")
    {
        RussianMessage = "Этот проект сохранён более новой версией Motiff Lab: здесь он открыт только для чтения и не сохраняется. Обновите приложение, чтобы работать с ним.",
        ReadOnly = true,
    };

    /// <summary>
    /// The project a file holds, of any version from 1 to <see cref="Version"/>, converted to <see cref="Version"/> in
    /// memory: the same file always gives the same project. A file of a later version whose "minReader" is
    /// <see cref="Readable"/> or lower is read as a file of this layout and opens read-only (<see cref="Project.Newer"/>,
    /// 0026 S6); one without "minReader", or with a larger one, is refused before any other field is read.
    /// </summary>
    public static Project Read(ReadOnlySpan<byte> data)
    {
        using (JsonDocument document = Parse(data))
        {
            JsonElement root = document.RootElement;
            if (root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("format", out JsonElement format) || format.ValueKind != JsonValueKind.String || format.GetString() != FormatName)
            {
                throw ProjectFileException.NotAProject();
            }

            int version = Integer(root, "version");
            int? minReader = MinReaderOf(root, version);
            // Versions 16 to 21 share a layout, and builds 0.6 to 1.0 wrote version 16 with the values they knew: an unknown
            // value, setting or operation in any of them is read as in a file of today's version (0026 S6).
            var unknowns = new Unknowns(version >= LayersVersion);
            Project project = version >= LayersVersion ? ReadLayers(root, version, unknowns) : ReadEarlier(root, version, unknowns);
            project = unknowns.KeptIn(project).WithProvenanceKept().Described(Math.Min(version, Version));
            // Version 27 (0047) names a bar as it is printed; an earlier one counted a bar longer than its signature as several.
            project = version < 27 ? BarsBefore27.Migrated(project) : project;
            return version > Newest ? project with { Newer = new NewerFile(version, minReader!.Value) } : project;
        }
    }

    /// <summary>
    /// The oldest version whose reader may open the file, null before version 18; refuses a file this build may not read as
    /// saved by a newer version, and one that names no version or no reader it should as damaged.
    /// </summary>
    private static int? MinReaderOf(JsonElement root, int version)
    {
        int? minReader = root.TryGetProperty("minReader", out _) ? Integer(root, "minReader") : null;
        int newest = version > Newest ? Readable : Newest;
        if (minReader > newest || (version > Newest && minReader is null))
        {
            throw new ProjectFileException("This project was saved by a newer version of Motiff Lab. Update the app and try again.")
            {
                RussianMessage = "Этот проект сохранён более новой версией Motiff Lab. Обновите приложение и попробуйте ещё раз.",
            };
        }

        if (version < 1)
        {
            throw Damaged("version");
        }

        // Every file of version 18 or later carries "minReader" (#315); one above this build's was refused above as newer.
        if (version >= FirstWithMinReader && minReader is null or < 1)
        {
            throw Damaged("minReader");
        }

        return minReader;
    }

    private static Project ReadLayers(JsonElement root, int version, Unknowns unknowns)
    {
        JsonElement workspace = Property(root, WorkspacePath, JsonValueKind.Object);
        string? working = workspace.TryGetProperty("working", out _) ? Text(workspace, "working") : null;
        Dictionary<string, IReadOnlyList<UnknownField>> fields = new(StringComparer.Ordinal);
        KeepFields(fields, "", root, RootFields);
        KeepFields(fields, WorkspacePath, workspace, s_workspaceFields);
        Project project = ReadWork(root, workspace, version, unknowns);
        foreach ((string path, IReadOnlyList<UnknownField> kept) in unknowns.Fields)
        {
            fields[path] = kept;
        }

        (project, List<PieceOriginal> described) = ReadOriginalsLayer(project, Property(root, OriginalsList, JsonValueKind.Array), unknowns, fields, later: version > Newest);
        project = ReadNotesLayer(project, Property(root, NotesList, JsonValueKind.Array), working, unknowns, fields, later: version > Newest);
        // The descriptions the piece's own data shows are worked out again, as for every earlier file, so they follow it.
        IReadOnlyList<PieceOriginal> derived = PieceOriginals.Derived(project);
        return project with
        {
            // Version 18 (#317): the ids the piece was known by before; its own is not one of them and is dropped.
            FormerIds = root.TryGetProperty("formerIds", out JsonElement former) ? [.. DistinctTexts(former, "formerIds").Where(each => each != project.Id)] : [],
            KeptOriginals = [.. described.Where(original => !derived.Contains(original))],
            // An idea or a motif built on the working notes says nothing more in memory, as one of an earlier file.
            Observations = [.. project.Observations.Select(observation => observation.Notes == working ? observation with { Notes = null } : observation)],
            Motifs = [.. project.Motifs.Select(motif => motif.Notes == working ? motif with { Notes = null } : motif)],
            UnknownFields = fields,
        };
    }

    /// <summary>
    /// The envelope of a project file (0026 S2): the format's name, a version of 1 or more (a later one too), the id and
    /// file name, a time it was last opened, and how many motifs, variations, resume points and ideas it keeps (the
    /// workspace's from version 16, the top level's before; none where a list is not there). Nothing else is read, so a file
    /// with a value this build does not know, or of a later version, passes.
    /// </summary>
    /// <exception cref="ProjectFileException">Not JSON, not a project file, or its envelope is damaged.</exception>
    public static ProjectEnvelope ReadEnvelope(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = Parse(data);
        JsonElement root = document.RootElement;
        if (root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("format", out JsonElement format) || format.ValueKind != JsonValueKind.String || format.GetString() != FormatName)
        {
            throw ProjectFileException.NotAProject();
        }

        int version = Integer(root, "version");
        if (version < 1)
        {
            throw Damaged("version");
        }

        JsonElement work = version >= LayersVersion && root.TryGetProperty("workspace", out JsonElement workspace) && workspace.ValueKind == JsonValueKind.Object ? workspace : root;
        return new ProjectEnvelope(Text(root, "id"), version, Text(root, "fileName"), JsonRead.Time(root, "lastOpened"))
        {
            MotifCount = Count(work, "motifs"),
            VariationCount = Count(work, "variations"),
            ResumeCount = Count(work, "resumePoints"),
            IdeaCount = Count(work, "observations"),
        };
    }

    private static int Count(JsonElement parent, string name) =>
        parent.TryGetProperty(name, out JsonElement list) && list.ValueKind == JsonValueKind.Array ? list.GetArrayLength() : 0;

    /// <summary>One stroke in the pencil layer's shape (<see cref="MarksCodec.ReadStroke"/>): the facade (0020) reads a request's strokes with it.</summary>
    internal static InkStroke ReadStroke(JsonElement stroke) => MarksCodec.ReadStroke(stroke);

    /// <summary>One stroke in the pencil layer's shape (<see cref="MarksCodec.WriteStroke"/>), its start written by <paramref name="place"/>: the facade's marks answers write it so.</summary>
    internal static void WriteStroke(Utf8JsonWriter json, InkStroke stroke, Action<Utf8JsonWriter, InkStroke> place) => MarksCodec.WriteStroke(json, stroke, place);

    /// <summary>A filter as the file writes a range's (<see cref="SpanCodec.WriteFilter"/>), the hand named by <paramref name="handName"/>: the facade's answers use the same shape.</summary>
    internal static void WriteFilter(Utf8JsonWriter json, string name, SelectionFilter filter, Func<Hand, string> handName) => SpanCodec.WriteFilter(json, name, filter, handName);

    /// <summary>A key signature as the file writes an assembly's (<see cref="AssemblyCodec.WriteKeySignature"/>): the facade's answers use the same shape.</summary>
    internal static void WriteKeySignature(Utf8JsonWriter json, KeySignature key) => AssemblyCodec.WriteKeySignature(json, key);

    /// <summary>A mark «что не так» as the file keeps it, in an object already open (check's "marks").</summary>
    internal static void WriteReadingMark(Utf8JsonWriter json, ReadingMark mark) => OriginCodec.WriteMark(json, mark);

    /// <summary>"fingering" as the file writes it (<see cref="MarksCodec.WriteFingering"/>): the facade's marks answer writes it too.</summary>
    internal static void WriteFingering(Utf8JsonWriter json, IEnumerable<Fingering> fingering) => MarksCodec.WriteFingering(json, fingering);

    /// <summary>One variation step as the file writes it (<see cref="VariationCodec.WriteStep"/>): the facade (0020) uses the same shape.</summary>
    internal static void WriteStep(Utf8JsonWriter json, SavedStep step) => VariationCodec.WriteStep(json, step);
}