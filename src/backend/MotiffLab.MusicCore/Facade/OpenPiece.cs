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
    /// What the assistant's calls read of the piece (<see cref="AssistantRequest.Calls"/>, corrections.acceptDraft), as it is at
    /// this moment: a question's context is built from it anew each time. The musician's phrases go with the project, as
    /// theirs; nothing is read over them (decision record 0043, section 5).
    /// </summary>
    internal AssistantPiece Assistant => Corrections.ToAssistant(State);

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

    /// <summary>Keeps how the musician reads the piece; what was read with the reading before is read again when asked.</summary>
    internal void Keep(OwnReading reading)
    {
        Project = Project with { OwnReading = reading };
        ReadStructure();
        Selection.ForgetUnderstanding();
    }

    /// <summary>The structure read again from the notes as they are now, in the language set, over the project's phrases.</summary>
    [MemberNotNull(nameof(Structure))]
    private void ReadStructure() =>
        Structure = PieceStructure.Of(Notes, Piece.Meter, Project.Phrases, Piece.End, KeySignature.InForce(Piece.Keys, Tick.Zero), Words).In(Project.OwnReading);

    /// <summary>
    /// {"language", "naming"? ("letters", the default, or "syllables", <see cref="Words.NotesSetting"/>)}: the language and the notes'
    /// names of every text from here on; what was said before is read again when asked.
    /// </summary>
    private string Language(Request request)
    {
        Words = Words.For(request.Required("language"), request.Text("naming"));
        ReadStructure();
        Selection.ForgetUnderstanding();
        return Answer.Write(json => json.WriteString("language", Words.IsRussian ? "ru" : "en"));
    }

    /// <summary>
    /// Notation as MEI (0008): the piece, or the variation in place; and an excerpt of bars engraved on
    /// its own, with ossias above the original bar for bar (0018, section 4; preparation item 10). An ossia may be
    /// another version by its id, as the comparison layer over the whole piece or above an excerpt (0022, sections 4 and 5).
    /// "semitones" (version 1.10) writes all of it in another key (<see cref="InKey"/>), and "key" says which.
    /// "staff": "top" writes the piece's top staff alone (<see cref="NotationRequest.TopStaff"/>).
    /// The whole piece breaks where each line and page it keeps begins (<see cref="NotationStyle.Lines"/>). The piece is with the
    /// tries that stand in it; "written": true leaves them out (<see cref="TriesView"/>).
    /// </summary>
    private string Notation(Request request)
    {
        string of = request.Text("of") ?? "piece";
        KeyView view = of == "piece" ? TriesView.Shown(this, request) : InKey(request);
        NotationStyle asked = NotationStyle.Of(request, Project, Piece, () => Selection.Required().Span);
        (NotationOssia[] ossias, PerformanceLayerNotes?[] layers) = Ossias(request, asked.Heard, asked.Readable, view);
        NotationStyle style = asked with { Ossias = ossias };
        GeneratedNotation notation = of switch
        {
            "piece" => PieceNotation.Whole(Piece, view, style, Project.ChangesNotes || view.AreNot(Notes)),
            "variation" => PieceNotation.Of(Piece, view, [.. view.Moved(InPlace(Selection.Shown()))], style),
            _ => throw FacadeException.BadRequest("\"of\" is \"piece\" or \"variation\"."),
        };
        // The piece's own notes heard written grey on a frame from the Notes, in the comparison's colour of a likely artefact (0037, section 7).
        IReadOnlyList<string>? grey = of == "piece" ? Piece.Bars?.Reference?.Overtones ?? [] : null;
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
        SavedPerformance?[] versions = [.. NotationRequest.OssiaSources(request).Select(Project.FindPerformance)];
        PerformanceLayerNotes?[] layers = [.. versions.Select(version => version is null ? null : PerformancesSession.Layer(State, Printed, version, artefacts))];
        NotationOssia[] ossias = [.. NotationRequest.OssiaSources(request).Select((source, index) => layers[index] is { } layer
            ? new NotationOssia(versions[index]!.Name, layer.Notes, AsHeard: true, Pedal: PerformancesSession.Pedal(versions[index]!), Recording: true)
            : Ossia(source, heard, readable))];
        return ([.. ossias.Select(ossia => ossia with { Notes = [.. view.Moved(ossia.Notes)] })], layers);
    }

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
    /// names it writes, spelled for the keys the score is written in, as <see cref="Words.Notes"/> names notes; "semitones" (version 1.10) the notes in another key, named as the score writes them. With the tries that stand in the piece (<see cref="TriesView"/>).
    /// </summary>
    private string Roll(Request request)
    {
        KeyView view = TriesView.Shown(this, request);
        PlaybackScore score = PlaybackScore.FromPiece(Piece);
        if (Project.ChangesNotes || view.AreNot(Notes))
        {
            score = score.WithNotes(view.Notes);
        }

        RollPayload payload = PianoRollData.Create(view.Notes, score);
        RollNames names = PianoRollData.Names(view.Notes, view.Written, Words, view.Spelling);
        return Answer.Write(json => RollAnswer.Write(json, payload, names));
    }

    /// <summary>
    /// What plays: the piece, the variation heard, the variation in place, another version, the guitar version (0038,
    /// "of": "guitar", see <see cref="GuitarNotes"/>), the rhythm without pitch ("of": "rhythm", <see cref="RhythmSound"/>) or the
    /// chords' round of "span" ("of": "chords", <see cref="ChordRound"/>), its bass or chords one a bar ("of": "now", <see cref="PlayNowRequest"/>),
    /// with "hands" ("right" or "left", #328 within contract 12) only that hand's notes, as the web app plays a hand
    /// alone; "semitones" (version 1.10) whatever plays in another key (<see cref="InKey"/>). The piece and its rhythm sound with the tries
    /// that stand in it; "written": true leaves them out (<see cref="TriesView"/>). The request's words and the
    /// answer: <see cref="PlaybackRequest"/>.
    /// </summary>
    private string Playback(Request request)
    {
        Hand? hand = PlaybackRequest.HandAlone(request);
        KeyView view = InKey(request);
        IEnumerable<Note>? notes = (request.Text("of") ?? "piece") switch
        {
            "piece" => TriesView.Shown(this, request) is var shown && (Project.ChangesNotes || hand is not null || shown.AreNot(Notes)) ? shown.Notes : null,
            "heard" => view.Moved(Selection.Variation().Heard),
            "inPlace" => view.Moved(InPlace(Selection.Shown())),
            "version" => view.Moved(PerformancesSession.Layer(State, Printed, Performance(request), artefacts: false).Notes),
            "guitar" => GuitarNotes(request, view),
            "rhythm" => RhythmSound.Of(TriesView.Shown(this, request).Notes),
            "draft" => view.Moved(InPlace(AssistantRequest.Draft(request, Assistant).Variation)),
            "chords" => ChordRound.Strokes(ChordRoundRequest.Bars(State, view, request)),
            "now" => PlayNowRequest.Notes(State, view, request),
            _ => throw FacadeException.BadRequest("\"of\" is \"piece\", \"heard\", \"inPlace\", \"version\", \"guitar\", \"rhythm\", \"chords\", \"now\" or \"draft\"."),
        };
        return PlaybackRequest.Write(request, Piece, hand is { } alone ? notes!.Where(SelectionFilter.ForHand(alone).Matches) : notes, PlaybackHands.Of(Notes), Project.Scan);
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
        if (!Project.HasNotes)
        {
            // The notes open here were just removed from the piece: what is worked on in them is with them.
            return System.Text.Encoding.UTF8.GetString(ProjectFile.Save(Project));
        }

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