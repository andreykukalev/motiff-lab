using System.Diagnostics.CodeAnalysis;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// One open piece (0020): its project, the imported piece, the notes with the player's corrections and
/// the phrases; the one primary selection (0013) with what was understood about it and the variation chain
/// a Try chip starts are its <see cref="SelectionSession"/>, the corrections' draft and layer its
/// <see cref="CorrectionsSession"/>, the drafts kept for drafts.undo and the rules of its sources its
/// <see cref="SourcesSession"/>, the rules of the versions compared with it <see cref="PerformancesSession"/>, the rules of the
/// marks and the bookmarks <see cref="MarksSession"/> (audit W1.7). The iPad app's orchestration of music-core, kept in one place.
/// </summary>
internal sealed partial class OpenPiece
{
    private OpenPiece(Project project, ImportedPiece piece, IReadOnlyList<Note> notes, Words words, IdSource ids)
    {
        _project = project with { Phrases = project.Phrases.In(piece.End) };
        Piece = piece;
        Notes = notes;
        Words = words;
        Ids = ids;
        ReadStructure();
    }

    /// <summary>
    /// The project. The musician's phrases are its own (<see cref="Project.Phrases"/>), so whatever replaces it (an edit, a
    /// merge, work that followed other notes), setting it reads the structure over them as they stand in this piece.
    /// </summary>
    public Project Project
    {
        get => _project;
        private set
        {
            OwnPhrases phrases = value.Phrases.In(Piece.End);
            _project = phrases.Equals(value.Phrases) ? value : value with { Phrases = phrases };
            Structure = Structure.With(phrases);
        }
    }

    private Project _project;

    /// <summary>Where the ids of what is made in the piece come from: the facade's (<see cref="MusicCoreFacade(IdSource)"/>).</summary>
    public IdSource Ids { get; }

    public ImportedPiece Piece { get; private set; }

    /// <summary>The imported notes with the project's corrections and the bars taken from performances applied.</summary>
    public IReadOnlyList<Note> Notes { get; private set; }

    public Words Words { get; private set; }

    /// <summary>
    /// The structure of the piece (#347, 0043): the musician's own phrases (the project's) and what is read over them, the
    /// closes, the sections of the form and the motifs, read once; <c>phrases</c>, the Contents (<c>dna</c>'s form) and
    /// Structure bookmarks all read it.
    /// </summary>
    public PieceStructure Structure { get; private set; }

    /// <summary>The selection and what is understood about it, the variation chain and the working motif (<see cref="SelectionSession"/>).</summary>
    internal SelectionSession Selection { get; } = new();

    /// <summary>The corrections' draft, the draft accepted last and the layer they are laid with (<see cref="CorrectionsSession"/>).</summary>
    internal CorrectionsSession Corrections { get; } = new();

    /// <summary>
    /// For Notes or a draft opened only to be shown (sources.notes.open, drafts.open): the piece they were opened from and
    /// what is shown; null for a piece open to work on.
    /// </summary>
    internal ShownView? ShownFrom { get; private set; }

    /// <summary>
    /// True for Notes or a draft opened only to be shown: the facade answers the calls that show them and refuses every
    /// other (<see cref="MusicCoreFacade"/>).
    /// </summary>
    internal bool ReadOnly => ShownFrom is not null;

    /// <summary>The piece as the sessions read it now.</summary>
    internal SessionPiece State => new(Project, Piece, Notes, Structure, Words, Ids);

    /// <summary>This piece, open only to be shown from now on, as <paramref name="shown"/> says.</summary>
    /// <param name="spelling">A draft's: how it writes the notes its places moved to another key (<see cref="ShownSpelling"/>).</param>
    internal OpenPiece AsReadOnly(ShownView shown, TransposedSpelling? spelling = null)
    {
        ShownFrom = shown;
        ShownSpelling = spelling;
        return this;
    }

    /// <summary>A new project for a file the player just imported; the passage picked is saved as its first motif.</summary>
    public static OpenPiece Import(string id, string fileName, byte[] data, Words words, DateTimeOffset now, IdSource ids)
    {
        PieceImportResult result = PieceImporter.Import(fileName, data);
        if (result.Piece is not { } piece)
        {
            ImportRejection rejection = result.Rejection!;
            throw new FacadeException("import", $"{rejection.Text(words)} {rejection.TipIn(words)}".Trim()) { Data = { ["reason"] = JsonWrite.Name(rejection.Reason), ["tip"] = rejection.TipIn(words) } };
        }

        var imported = new OpenPiece(Project.Create(id, fileName, data, now), piece, piece.Notes, words, ids);
        imported.Selection.SaveBeside(imported.State);
        return imported;
    }

    /// <summary>
    /// A new project from a recording heard in parts (0014, 0016), as the web app makes one: the parts' notes joined
    /// ("milliseconds", "parts" and "levels" as for performance.add), marked detected, written in the bars worked out from them when
    /// some fit ("tempo": "live" finds the beat afresh in each section, <see cref="LiveTempoRequest"/>), with the transcription's
    /// engine ("engine"), its seams and the Check flags it raises.
    /// </summary>
    public static OpenPiece Transcribe(string id, string fileName, Request heard, Words words, DateTimeOffset now, IdSource ids)
    {
        string name = Path.ChangeExtension(string.IsNullOrWhiteSpace(fileName) ? "recording" : fileName, ".mid");
        (byte[] midi, TranscriptionOrigin origin, IReadOnlyList<CheckFlag> check, _) = Heard(name, heard, words);
        Project project = Project.Create(id, name, midi, now) with { Transcription = origin, Check = check };
        return Open(ProjectFile.Write(project), words, ids);
    }

    /// <summary>
    /// The notes heard in a recording sent in parts ("milliseconds", "parts", "levels", "engine", "sentFromMs", "tempo"),
    /// joined, with the bars worked out from them, the transcription's origin and the Check flags it raises; since v1.8
    /// (0037) the bars from the piece's Notes "reference" names and what the player "entered" (<see cref="FrameRequest"/>),
    /// with what the Notes gave (null when none were asked for).
    /// </summary>
    /// <param name="project">The piece the recording is heard in; null for a new piece.</param>
    internal static (byte[] Midi, TranscriptionOrigin Origin, IReadOnlyList<CheckFlag> Check, FrameFound? Found) Heard(string name, Request heard, Words words, Project? project = null)
    {
        byte[] midi = JoinedParts(heard);
        PieceImportResult result = PieceImporter.Import(name, midi);
        if (result.Piece is not { } imported || imported.Midi is null)
        {
            ImportRejection? rejection = result.Rejection;
            throw new FacadeException("import", rejection is null ? "The notes heard could not be read." : $"{rejection.Text(words)} {rejection.TipIn(words)}".Trim());
        }

        long milliseconds = heard.Long("milliseconds")!.Value;
        IReadOnlyList<RecordingPart> plan = PlanOf(heard, milliseconds);
        FrameRequest.Written written = FrameRequest.Write(imported, heard, project);
        long? sentFrom = heard.Long("sentFromMs");
        if (sentFrom is < 0)
        {
            throw FacadeException.BadRequest("\"sentFromMs\" is where the stretch sent starts in the recording file, 0 or later.");
        }

        var origin = new TranscriptionOrigin(heard.Text("engine") ?? "unknown engine", written.Bars)
        {
            Seams = plan.Count > 1 ? RecordingParts.Seams(plan) : [],
            SentFromMilliseconds = sentFrom,
            Entered = written.Entered,
        };
        return (midi, origin, CheckFlag.FromTranscription(origin, midi, written.Piece), written.Found);
    }

    /// <summary>
    /// A saved project, with its first motif back as the selection and that motif's variation (with no motif opened, the
    /// passage picked is saved beside the saved ones); the corrections laid over the notes as <paramref name="layer"/> says
    /// (version 0.5), strictly by default.
    /// </summary>
    /// <param name="asTheFileSays">The corrections are left out when the file says the player turned them off ("editsOff"), whatever <paramref name="layer"/> says.</param>
    public static OpenPiece Open(byte[] projectFile, Words words, IdSource ids, EditsLayer layer = EditsLayer.Strict, bool asTheFileSays = false)
    {
        Project project;
        try
        {
            project = ProjectFile.Read(projectFile);
        }
        catch (ProjectFileException exception)
        {
            throw Damaged(exception, words);
        }

        return Open(project, words, ids, asTheFileSays && project.EditsOff ? EditsLayer.Off : layer);
    }

    /// <summary>
    /// A project as it is in memory, not read from its file: a view the piece opens to be shown (a draft, other Notes), whose
    /// music keeps what its file does not write, such as where each tempo of a draft's places comes from.
    /// </summary>
    public static OpenPiece Open(Project project, Words words, IdSource ids, EditsLayer layer = EditsLayer.Strict)
    {
        ArgumentNullException.ThrowIfNull(project);
        OpenedProject opened;
        try
        {
            opened = OpenedProject.Open(project, layer);
        }
        catch (ProjectFileException exception)
        {
            throw Damaged(exception, words);
        }

        var result = new OpenPiece(opened.Project, opened.Piece, opened.Notes, words, ids);
        if (opened.Motifs.Count > 0)
        {
            Motif motif = opened.Motifs[0];
            (SavedVariation? saved, VariationChain? chain) = opened.Variations.FirstOrDefault(variation => variation.Saved.MotifId == motif.Id);
            result.Selection.Start(result.State, motif, saved, chain);
        }
        else
        {
            result.Selection.SaveBeside(result.State);
        }

        result.StartLayer(opened);
        return result;
    }

    private static FacadeException Damaged(ProjectFileException exception, Words words) =>
        new("import", exception.Text(words)) { Data = { ["reason"] = "damaged" } };

    /// <summary>
    /// What the assistant's tools read of the piece (<see cref="AssistantRequest.Calls"/>, corrections.acceptDraft): never the
    /// musician's phrases or what is read over them, until the consent names them (decision record 0043, section 5).
    /// </summary>
    internal AssistantPiece Assistant => new(Piece, Notes, Project.Check ?? [], Words);

    public void Summary(Utf8JsonWriter json)
    {
        Answer.Project(json, "project", Project);
        json.WriteStartObject("summary");
        Answer.Piece(json, Piece, Notes, withNotes: false, Words);
        json.WriteEndObject();
        json.WriteString("language", Words.IsRussian ? "ru" : "en");
        if (Selection.Current is { } selection)
        {
            SelectionAnswer(json, selection);
        }
        else
        {
            json.WriteNull("selection");
        }

        json.WriteBoolean("hasVariation", Selection.Chain is not null);
        if (Corrections.Laid(State) is { } laid)
        {
            json.WriteStartObject("edits");
            json.WriteNumber("count", Project.Edits.Edits.Count);
            Answer.Layer(json, laid, Words);
            json.WriteEndObject();
        }
    }

    /// <summary>The printed notes with the player's corrections, as the corrections' layer lays them: what every performance is compared with.</summary>
    private IReadOnlyList<Note> Printed => Corrections.Corrected(State);

    /// <summary>The notes read again after the corrections or the bars taken changed (<see cref="PerformancesSession.NotesWithTakes"/>), and what was worked out from them.</summary>
    private void RefreshNotes()
    {
        Notes = PerformancesSession.NotesWithTakes(Printed, Project);
        ReadStructure();
        Selection.ForgetUnderstanding();
    }

    /// <summary>
    /// The notes read again (<see cref="RefreshNotes"/>) and, when they changed, the selection kept over them and the
    /// variation made from the old ones gone (<see cref="SelectionSession.FollowNotes"/>, E-score-1): after corrections
    /// dropped, bars taken or restored, or a version with bars taken from it taken away. Notes that stay the same (bars
    /// restored that were never taken) keep the variation in progress.
    /// </summary>
    private void RefreshNotesFollowingSelection()
    {
        IReadOnlyList<Note> before = Notes;
        RefreshNotes();
        if (!before.SequenceEqual(Notes))
        {
            Selection.FollowNotes(State);
        }
    }

    /// <summary>The structure read again from the notes as they are now, in the language set, over the project's phrases.</summary>
    [MemberNotNull(nameof(Structure))]
    private void ReadStructure() =>
        Structure = PieceStructure.Of(Notes, Piece.Meter, Project.Phrases, Piece.End, KeySignature.InForce(Piece.Keys, Tick.Zero), Words);

    private string Language(Request request)
    {
        Words = Words.For(request.Required("language"));
        ReadStructure();
        Selection.ForgetUnderstanding();
        return Answer.Write(json => json.WriteString("language", Words.IsRussian ? "ru" : "en"));
    }

    /// <summary>
    /// Notation as MEI (0008): the piece, or the variation in place; and an excerpt of bars engraved on
    /// its own, with ossias above the original bar for bar (0018, section 4; preparation item 10). An ossia may be
    /// another version by its id, as the comparison layer over the whole piece or above an excerpt (0022, sections 4 and 5).
    /// "semitones" (version 1.10) writes all of it in another key (<see cref="InKey"/>), and "key" says which.
    /// "staff": "top" writes the piece's top staff alone (<see cref="TopStaff"/>).
    /// </summary>
    private string Notation(Request request)
    {
        string of = request.Text("of") ?? "piece";
        string title = request.Text("title") ?? Path.GetFileNameWithoutExtension(Piece.FileName);
        bool readable = request.Bool("readable") ?? true;
        bool reading = ForReading(request);
        bool heard = Transcribed.IsHeard(Piece);
        KeyView view = InKey(request);
        BarRange? bars = ExcerptOf(request);
        bool topStaff = TopStaff(request);
        (NotationOssia[] ossias, PerformanceLayerNotes?[] layers) = Ossias(request, heard, readable, view);
        bool generated = heard || Project.ChangesNotes || bars is not null || ossias.Length > 0 || view.Spelling is not null || topStaff;
        GeneratedNotation notation;
        IReadOnlyList<string>? grey = null;
        if (of == "piece")
        {
            grey = GreyNotes;
            Dictionary<string, WrittenFinger> fingers = WrittenFingers(request, own: view.Semitones == 0);
            notation = generated
                ? Generate(view, view.Notes, Piece.End, title, heard, readable, bars, ossias, reading, recording: true, fingers, topStaff)
                : Piece.MusicXml is { } xml ? NotationGenerator.FromMusicXml(xml, title, PlaybackScore.FromPiece(Piece).Tempos, fingers) : NotationGenerator.FromMidi(Piece.Midi!, title, tempos: PlaybackScore.FromPiece(Piece).Tempos, fingers: fingers);
        }
        else if (of == "variation")
        {
            Note[] notes = [.. view.Moved(InPlace(Selection.Shown()))];
            Tick end = notes.Length == 0 ? Piece.End : notes.Max(note => note.Span.End);
            notation = Generate(view, notes, end > Piece.End ? end : Piece.End, title, heard, readable, bars, ossias, reading);
        }
        else
        {
            throw FacadeException.BadRequest("\"of\" is \"piece\" or \"variation\".");
        }

        return Answer.Write(json =>
        {
            Answer.Notation(json, notation, layers, grey);
            KeyAnswer(json, view);
        });
    }

    /// <summary>
    /// The ossias "ossia" asks for, their notes in the key of <paramref name="view"/>, and the comparison layer of each that
    /// is another version (0022, section 4): engraved as that layer has it, likely artefacts only with "artefacts".
    /// </summary>
    private (NotationOssia[] Ossias, PerformanceLayerNotes?[] Layers) Ossias(Request request, bool heard, bool readable, KeyView view)
    {
        bool artefacts = request.Bool("artefacts") ?? false;
        SavedPerformance?[] versions = [.. OssiaSources(request).Select(Project.FindPerformance)];
        PerformanceLayerNotes?[] layers = [.. versions.Select(version => version is null ? null : PerformancesSession.Layer(State, Printed, version, artefacts))];
        NotationOssia[] ossias = [.. OssiaSources(request).Select((source, index) => layers[index] is { } layer
            ? new NotationOssia(versions[index]!.Name, layer.Notes, AsHeard: true, Pedal: PerformancesSession.Pedal(versions[index]!), Recording: true)
            : Ossia(source, heard, readable))];
        return ([.. ossias.Select(ossia => ossia with { Notes = [.. view.Moved(ossia.Notes)] })], layers);
    }

    /// <summary>«Для чтения» (version 0.5): the score for reading with the marks of the playing that matter, "reading": "marks".</summary>
    private static bool ForReading(Request request) => request.Text("reading") switch
    {
        null => false,
        "marks" => true,
        _ => throw FacadeException.BadRequest("\"reading\" is \"marks\": the score for reading with the marks of the playing that matter."),
    };

    /// <summary>"staff": "top" writes the top staff of the piece alone (the start of a phrase in the phrase map, brief 4.3.18).</summary>
    private static bool TopStaff(Request request) => request.Text("staff") switch
    {
        null => false,
        "top" => true,
        _ => throw FacadeException.BadRequest("\"staff\" is \"top\": the top staff alone."),
    };

    /// <summary>The piece's own notes heard written grey on a frame from the Notes, in the comparison's colour of a likely artefact (0037, section 7); none without one.</summary>
    private IReadOnlyList<string> GreyNotes => Piece.Bars?.Reference?.Overtones ?? [];

    /// <summary>The bars a request names in "bars" {first, last}, or "bars": "selection" for the selection's; null for the whole piece.</summary>
    private BarRange? ExcerptOf(Request request) => ExcerptOf(request, Piece.Meter, Piece.End, () => Selection.Required().Span);

    /// <summary>
    /// The bars a request names in "bars" {first, last} of music with <paramref name="meter"/> ending at
    /// <paramref name="end"/>, or "bars": "selection" for <paramref name="selection"/>'s (a bad request without one); null
    /// for the whole (also <c>drafts.guitar</c>).
    /// </summary>
    internal static BarRange? ExcerptOf(Request request, MeterMap meter, Tick end, Func<TickSpan>? selection)
    {
        if (!request.Has("bars"))
        {
            return null;
        }

        if (request.Element("bars") is { ValueKind: JsonValueKind.String } named)
        {
            if (named.GetString() != "selection" || selection is null)
            {
                throw FacadeException.BadRequest(selection is null ? "Send \"bars\" {first, last}." : "Send \"bars\" {first, last} or \"selection\".");
            }

            return BarRange.Of(meter, selection());
        }

        Request range = request.Object("bars");
        int first = range.Int("first") ?? throw FacadeException.BadRequest("Send \"bars\" {first, last} or \"selection\".");
        int last = range.Int("last") ?? first;
        int lowest = meter.FirstBarNumber;
        int highest = meter.BarAt(new Tick(Math.Max(0, end.Value - 1))).Number;
        if (first < lowest || last < first || last > highest)
        {
            throw FacadeException.BadRequest($"\"bars\" runs from {lowest} to {highest}, first before last.");
        }

        return new BarRange(first, last);
    }

    /// <summary>What a request asks to engrave above the original: "ossia" as one source or a list of up to two.</summary>
    private static IReadOnlyList<string> OssiaSources(Request request)
    {
        if (!request.Has("ossia"))
        {
            return [];
        }

        IReadOnlyList<string> sources = request.Element("ossia") is { ValueKind: JsonValueKind.String } one ? [one.GetString()!] : request.Texts("ossia");
        if (sources.Count is 0 or > MaxOssias)
        {
            throw FacadeException.BadRequest($"\"ossia\" names one or {MaxOssias} sources: \"variation\", \"asPlayed\", an idea's id or another version's id.");
        }

        return sources;
    }

    /// <summary>The most ossias above one excerpt: two variations side by side for comparison (0018, section 4).</summary>
    public const int MaxOssias = 2;

    /// <summary>
    /// An ossia's notes and label: the variation heard now (only the passage it changed), the piece written as played
    /// for a transcription, or a kept idea's variation.
    /// </summary>
    private NotationOssia Ossia(string source, bool heard, bool readable)
    {
        if (source == "variation")
        {
            return new NotationOssia(Words.T("Variation", "Вариация"), Selection.Shown().Notes, AsHeard: heard && readable);
        }

        if (source == "asPlayed")
        {
            if (!heard)
            {
                throw FacadeException.Unavailable(Words.T("Only notes heard in a recording can be written as played.", "Как сыграно можно записать только ноты, услышанные в записи."));
            }

            PlaybackScore played = PlaybackScore.FromPiece(Piece);
            return new NotationOssia(Words.T("As played", "Как сыграно"), Notes, PlayedTempos: played.Tempos, Pedal: played.Pedal.Select(held => held.Span));
        }

        Observation idea = Project.Observations.FirstOrDefault(observation => observation.Id == source)
            ?? throw FacadeException.BadRequest($"\"ossia\" is \"variation\", \"asPlayed\", an idea's id or another version's id; there is no idea or version \"{source}\".");
        VariationChain? chain;
        try
        {
            chain = idea.Restore(Notes, Piece.Meter);
        }
        catch (ProjectFileException exception)
        {
            throw FacadeException.Unavailable(exception.Message);
        }

        Variation variation = chain?.Result ?? throw FacadeException.Unavailable(Words.T("This idea keeps a note, not a variation.", "В этой идее только заметка, вариации нет."));
        return new NotationOssia(idea.Name, variation.Notes, AsHeard: heard && readable);
    }

    /// <param name="reading">For notes heard, written for reading: with the marks of the playing that matter («Для чтения», <see cref="PlayedMarks.Significant"/>).</param>
    /// <param name="recording">For notes heard, written for reading: the piece's own, which take the reading rules (0037, section 6); a variation of them does not.</param>
    /// <param name="fingers">The fingers written by the notes (decision record 0039): the player's own and a suggestion shown.</param>
    /// <param name="view">The key the notes are written in: its key signatures and spelling (<see cref="InKey"/>).</param>
    private GeneratedNotation Generate(KeyView view, IEnumerable<Note> notes, Tick end, string title, bool heard, bool readable, BarRange? bars = null, IReadOnlyList<NotationOssia>? ossias = null, bool reading = false, bool recording = false, IReadOnlyDictionary<string, WrittenFinger>? fingers = null, bool topStaff = false)
    {
        IReadOnlyList<KeyChange> keys = view.Written;
        TransposedSpelling? spelling = view.Spelling;
        // The tempo is marked as music-core plays it (version 0.5.4): notated or the player's "♩ = 92", inferred "♩ ≈ 92".
        PlaybackScore played = PlaybackScore.FromPiece(Piece);
        if (!heard)
        {
            // Notes with a source record are written as the score prints them («Как напечатано», step 1).
            PrintedNotation? printed = Piece.MusicXml is { } source ? PrintedNotation.Of(source) : null;
            return NotationGenerator.Generate(notes, Piece.Meter, keys, end, title, bars: bars, ossias: ossias, spelling: spelling, tempos: played.Tempos, printed: printed, fingers: fingers, topStaff: topStaff);
        }

        // For reading the pedal holds the notes of the recording it sustains (v1.8 з-3а); as played it is written as "Ped." and "*".
        TickSpan[] pedal = [.. played.Pedal.Select(held => held.Span)];
        // The piece's own notes heard on a frame from the Notes take their bars' rhythm (0037, section 7; v1.8 з-5).
        IReadOnlyList<BeatPlaces?>? places = recording ? Piece.Bars?.Reference?.Places : null;
        if (readable && !reading)
        {
            return NotationGenerator.Generate(notes, Piece.Meter, keys, end, title, asHeard: true, pedal: pedal, bars: bars, ossias: ossias, spelling: spelling, tempos: played.Tempos, recording: recording, places: places, fingers: fingers, topStaff: topStaff);
        }

        if (readable)
        {
            return NotationGenerator.Generate(notes, Piece.Meter, keys, end, title, asHeard: true, playedTempos: played.Tempos, pedal: pedal, bars: bars, ossias: ossias, marks: PlayedMarks.Significant, spelling: spelling, tempos: played.Tempos, recording: recording, places: places, fingers: fingers, topStaff: topStaff);
        }

        return NotationGenerator.Generate(notes, Piece.Meter, keys, end, title, playedTempos: played.Tempos, pedal: pedal, bars: bars, ossias: ossias, spelling: spelling, tempos: played.Tempos, fingers: fingers, topStaff: topStaff);
    }

    /// <summary>The key signatures the score is written in: the piece's, or for notes heard without one the key worked out from them.</summary>
    private IEnumerable<KeyChange> NotationKeys(bool heard) => NotationKeys(heard, Piece.Keys, Notes);

    /// <summary>
    /// The keys the notation writes: for notes <paramref name="heard"/> in a recording whose source states no key, the key
    /// that fits them (<see cref="MusicalKey.OfHeard"/>); else the <paramref name="keys"/> stated, with seven sharps or flats
    /// at most (also <c>drafts.guitar</c>).
    /// </summary>
    internal static IEnumerable<KeyChange> NotationKeys(bool heard, IReadOnlyList<KeySignature> keys, IReadOnlyList<Note> notes) =>
        MusicalKey.WorkedOut(heard, keys, notes) is { } heardKey
            ? [new KeyChange(Tick.Zero, heardKey.Fifths)]
            : keys.Select(static key => key.Written);

    /// <summary>
    /// The piano roll's data (0018 section 4, within contract 4): the notes and bars packed as the roll reads them, and the
    /// names it writes, spelled for the keys the score is written in. "naming" is "letters", "syllables" or, by default,
    /// the piece's language's; "semitones" (version 1.10) the notes in another key, named as the score writes them.
    /// </summary>
    private string Roll(Request request)
    {
        KeyView view = InKey(request);
        PlaybackScore score = PlaybackScore.FromPiece(Piece);
        if (Project.ChangesNotes || view.Semitones != 0)
        {
            score = score.WithNotes(view.Notes);
        }

        NoteNaming naming = NoteNames.For(request.Text("naming"), Words);
        RollPayload payload = PianoRollData.Create(view.Notes, score);
        RollNames names = PianoRollData.Names(view.Notes, view.Written, naming, Words, view.Spelling);
        return Answer.Write(json => RollAnswer.Write(json, payload, names));
    }

    /// <summary>
    /// What plays: the piece, the variation heard, the variation in place, another version or the guitar version (0038,
    /// "of": "guitar", see <see cref="GuitarNotes"/>), with "hands" ("right" or "left", #328 within contract 12) only that
    /// hand's notes, as the web app plays a hand alone; "semitones" (version 1.10) whatever plays in another key
    /// (<see cref="InKey"/>). The answer says which hands the piece's notes carry and whether any was inferred ("hands").
    /// </summary>
    private string Playback(Request request)
    {
        Hand? hand = request.Text("hands") switch
        {
            null or "both" => null,
            "right" => Hand.Right,
            "left" => Hand.Left,
            _ => throw FacadeException.BadRequest("\"hands\" is \"both\", \"right\" or \"left\"."),
        };
        KeyView view = InKey(request);
        IEnumerable<Note>? notes = (request.Text("of") ?? "piece") switch
        {
            "piece" => Project.ChangesNotes || hand is not null || view.Semitones != 0 ? view.Notes : null,
            "heard" => view.Moved(Selection.Variation().Heard),
            "inPlace" => view.Moved(InPlace(Selection.Shown())),
            "version" => view.Moved(PerformancesSession.Layer(State, Printed, Performance(request), artefacts: false).Notes),
            "guitar" => GuitarNotes(request, view),
            _ => throw FacadeException.BadRequest("\"of\" is \"piece\", \"heard\", \"inPlace\", \"version\" or \"guitar\"."),
        };
        if (hand is { } alone)
        {
            notes = notes!.Where(SelectionFilter.ForHand(alone).Matches);
        }

        PlaybackScore score = PlaybackScore.FromPiece(Piece);
        if (notes is not null)
        {
            score = score.WithNotes(notes, pedalled: request.Text("of") != "guitar");
        }

        PlaybackHands hands = PlaybackHands.Of(Notes);
        return Answer.Write(json =>
        {
            Answer.Playback(json, score);
            Answer.Hands(json, hands);
        });
    }

    /// <summary>The piece's notes with the variation's in place of the ones it changed or removed.</summary>
    private Note[] InPlace(Variation variation)
    {
        var changed = variation.Changes.Select(change => change.Before.Id).Concat(variation.Removed.Select(note => note.Id)).ToHashSet(StringComparer.Ordinal);
        return [.. Notes.Where(note => !changed.Contains(note.Id)), .. variation.Notes];
    }

    /// <summary>
    /// The project file with the selection as the working motif and the chain as its variation, as
    /// the web app autosaves (S1-P1). The answer is the project file itself.
    /// </summary>
    private string Save(Request request)
    {
        DateTimeOffset? now = request.SentNow();
        (IReadOnlyList<SavedMotif> motifs, IReadOnlyList<SavedVariation> variations) = Selection.Saved(State, layerOff: Corrections.Layer == EditsLayer.Off);
        Project = Project with
        {
            Motifs = motifs,
            Variations = variations,
            LastOpened = now ?? Project.LastOpened,
        };
        // Corrections made in the note editor are kept only once the player saves them (testing item 15).
        return System.Text.Encoding.UTF8.GetString(ProjectFile.Save(Project with { Edits = Corrections.Kept(State) }));
    }
}