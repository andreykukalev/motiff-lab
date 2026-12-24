using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>
/// What the assistant's tools read (the AI companion study, section 4.2): the open piece, its notes as they are now (with
/// the player's corrections), its Check flags and the language. The tools never change it: every tool reads it and
/// answers, a proposing tool with a draft beside it. Reading a range is worked out once and kept.
/// </summary>
public sealed class AssistantPiece
{
    private NoteAddressBook? _addresses;
    private PieceStructure? _structure;
    private readonly Dictionary<(int From, int To, Hand? Hand), RangeReading> _readings = [];

    /// <param name="piece">The piece as imported, for its meter, keys, end and the file's own marks.</param>
    /// <param name="notes">The notes as the player sees them: the imported notes with the corrections applied.</param>
    /// <param name="check">The piece's Check flags, open and resolved.</param>
    /// <param name="words">The language of everything the tools write.</param>
    /// <param name="structure">
    /// The form and the closes the tools tell, read over phrases; null for none. The open piece gives none: what is read
    /// over the musician's phrases is not told until the app reads it from the notes (decision records 0043 and 0045).
    /// </param>
    public AssistantPiece(ImportedPiece piece, IReadOnlyList<Note> notes, IReadOnlyList<CheckFlag> check, Words words = default, PieceStructure? structure = null)
    {
        Piece = piece ?? throw new ArgumentNullException(nameof(piece));
        Notes = notes ?? throw new ArgumentNullException(nameof(notes));
        Check = check ?? throw new ArgumentNullException(nameof(check));
        Words = words;
        _structure = structure;
    }

    public ImportedPiece Piece { get; }

    public IReadOnlyList<Note> Notes { get; }

    public IReadOnlyList<CheckFlag> Check { get; }

    public Words Words { get; }

    /// <summary>
    /// The open project, whose title and musician's work a question's context tells (decision record 0045, section 3); null
    /// for a piece read on its own, such as a take in a draft, which has none.
    /// </summary>
    public Project? Project { get; init; }

    /// <summary>The project's corrections as they are laid over <see cref="Notes"/>; null while they are off, or without a project.</summary>
    public EditsApplied? Edits { get; init; }

    /// <summary>The musician's phrases as the piece shows them; none without a project.</summary>
    public OwnPhrases OwnPhrases => Project?.Phrases.In(Piece.End) ?? OwnPhrases.None;

    /// <summary>The musician's own chords, keys and sections, which the facts stand on; none without a project.</summary>
    internal OwnReading OwnReading => Project?.OwnReading ?? OwnReading.None;

    /// <summary>Names what of the musician's a fact stands on.</summary>
    internal OwnSupports Supports => new(OwnReading, Project?.PlayerTempo, Meter, Words);

    /// <summary>
    /// How far the model's tools read for the question being answered, set by <see cref="Context.ContextQuestion.About"/>;
    /// null where the player calls a tool, such as the draft made again for their «Принять».
    /// </summary>
    public ToolReach? Reach { get; internal set; }

    /// <summary>
    /// What the musician said for the question being answered, which a mark's place and words are checked against; set with
    /// <see cref="Reach"/>. Nothing until a question is asked, so no mark can be put.
    /// </summary>
    internal Actions.MusicianSaid Said { get; set; } = Actions.MusicianSaid.Nothing;

    public MeterMap Meter => Piece.Meter;

    /// <summary>
    /// The draft place the question is asked in (decision record 0034, section 6), whose base this piece is; null outside a
    /// draft. The draft's tools read it and refuse without it; set once, by <see cref="Drafts.DraftScope.Of"/>.
    /// </summary>
    public Drafts.DraftScope? Draft { get; internal set; }

    /// <summary>The first bar of the piece: 0 with a pickup, otherwise 1.</summary>
    public int FirstBar => Meter.FirstBarNumber;

    /// <summary>The last bar that holds the piece's end.</summary>
    public int LastBar
    {
        get
        {
            Tick end = Notes.Count == 0 ? Piece.End : Later(Piece.End, Notes.Max(static note => note.Span.End));
            return end == Tick.Zero ? FirstBar : Meter.BarAt(new Tick(end.Value - 1)).Number;
        }
    }

    /// <summary>Every note's address (<see cref="NoteAddress"/>).</summary>
    public NoteAddressBook Addresses => _addresses ??= NoteAddressBook.Of(Notes, Meter);

    /// <summary>The structure the tools tell: the one given, else that of a piece with no phrases, read once.</summary>
    public PieceStructure Structure => _structure ??= PieceStructure.Of(Notes, Meter, OwnPhrases.None, Piece.End, KeySignature.InForce(Piece.Keys, Tick.Zero), Words);

    /// <summary>The map of the piece, read with the musician's own chords and keys and with what of it is still to check.</summary>
    internal PieceDna Map() => Doubt.On(PieceDna.Build(Notes, Meter, Piece.Keys, Piece.End, null, null, Words, Structure, own: OwnReading));

    /// <summary>The recognised notes still to check: those in bars with an open Check flag about the notes (#352).</summary>
    public NoteDoubt Doubt => NoteDoubt.Of(Notes, Meter, CheckFlag.DoubtfulBars(Check), Words);

    /// <summary>Why bars <paramref name="from"/> to <paramref name="to"/> cannot be read, or null when they can.</summary>
    public string? RangeRefusal(int from, int to) => OutsideRefusal(from, to)
        ?? (to - from + 1 > MotifSelection.MaxBars
            ? Words.T($"A range spans at most {MotifSelection.MaxBars} bars.", $"Диапазон — не больше {MotifSelection.MaxBars} тактов.")
            : null);

    /// <summary>Why the piece has no bars <paramref name="from"/> to <paramref name="to"/>, however many they are; null when it has.</summary>
    internal string? OutsideRefusal(int from, int to)
    {
        if (from > to)
        {
            return Words.T($"The range starts at bar {from}, after its end at bar {to}.", $"Диапазон начинается с такта {from}, позже своего конца (такт {to}).");
        }

        return from < FirstBar || to > LastBar
            ? Words.T($"The piece has bars {FirstBar} to {LastBar}.", $"В пьесе такты с {FirstBar} по {LastBar}.")
            : null;
    }

    /// <summary>What music-core reads in bars <paramref name="from"/> to <paramref name="to"/>, in one hand or all: the same analysis as the Insights stream.</summary>
    /// <exception cref="ArgumentOutOfRangeException">The range is not one <see cref="RangeRefusal"/> allows.</exception>
    public RangeReading Read(int from, int to, Hand? hand = null)
    {
        if (RangeRefusal(from, to) is { } refusal)
        {
            throw new ArgumentOutOfRangeException(nameof(to), refusal);
        }

        if (_readings.TryGetValue((from, to, hand), out RangeReading? kept))
        {
            return kept;
        }

        TickSpan span = TickSpan.FromBounds(Meter.GetBar(from).Span.Onset, Meter.GetBar(to).Span.End);
        MotifSelection selection = MotifSelector.Select(Notes, Meter, span, hand is { } only ? SelectionFilter.ForHand(only) : SelectionFilter.All);
        return _readings[(from, to, hand)] = RangeReading.Of(this, selection);
    }

    /// <summary>The bars <paramref name="span"/> touches.</summary>
    internal (int From, int To) BarsOf(TickSpan span)
    {
        BarRange bars = BarRange.Of(Meter, span);
        return (bars.FirstBar, bars.LastBar);
    }

    private static Tick Later(Tick a, Tick b) => a > b ? a : b;
}

/// <summary>
/// What music-core read in a range, as the Insights stream reads it (the facade's understand): the line and key, the
/// structure, the character and the harmony, with the doubt of recognised notes still to check laid over them.
/// </summary>
public sealed record RangeReading(MotifSelection Selection, MotifAnalysis Motif, HarmonyAnalysis Harmony, StructureAnalysis Structure, IReadOnlyList<MotifFact> Character)
{
    /// <summary>Every fact of the range: the line's, the structure's, the character's and the harmony's, in that order.</summary>
    public IReadOnlyList<MotifFact> Facts => [.. Motif.Facts, .. Structure.Facts, .. Character, .. Harmony.Facts];

    /// <summary>The range's notes, in the selection's order.</summary>
    public IReadOnlyList<Note> NotesOf(IReadOnlyList<Note> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        var ids = Selection.NoteIds.ToHashSet(StringComparer.Ordinal);
        return [.. notes.Where(note => ids.Contains(note.Id)).OrderBy(note => note.Span.Onset).ThenBy(note => note.Pitch.MidiNumber).ThenBy(note => note.Id, StringComparer.Ordinal)];
    }

    internal static RangeReading Of(AssistantPiece piece, MotifSelection selection)
    {
        NoteDoubt doubt = piece.Doubt;
        ImportedPiece imported = piece.Piece;
        KeySignature? key = piece.OwnReading.SignatureAt(selection.Span.Onset, imported.Keys);
        IReadOnlyList<PhraseSpan> phrases = piece.Structure.Phrases;
        MotifAnalysis read = MotifAnalyzer.Analyze(piece.Notes, piece.Meter, selection, key, imported.MusicXml?.AccentMarks, phrases, piece.Words);
        HarmonyAnalysis harmony = doubt.On(HarmonyAnalyzer.Analyze(piece.Notes, piece.Meter, selection, read.Key?.Key, piece.Words, piece.OwnReading, read.Key is { FromNotes: true }), selection);
        StructureAnalysis structure = doubt.On(StructureAnalyzer.Analyze(piece.Notes, piece.Meter, selection, phrases, piece.Words), selection);
        IReadOnlyList<MotifFact> playing = PlayingFacts.Analyze(piece.Notes, piece.Meter, selection, harmony, read.Key?.Key, piece.Structure.Own, TempoProfile.OfPiece(imported)?.Usual, piece.Words);
        IReadOnlyList<MotifFact> character = doubt.On([.. MotifAnalyzer.AnalyzeCharacter(piece.Notes, piece.Meter, selection, key, CharacterContext.FromPiece(imported), piece.Words), .. playing], selection);
        MotifAnalysis motif = doubt.On(read, selection);
        OwnSupports supports = piece.Supports;
        return new RangeReading(
            selection,
            motif with { Facts = supports.On(motif.Facts, selection.Span) },
            harmony with { Facts = supports.On(harmony.Facts, selection.Span) },
            structure,
            supports.On(character, selection.Span));
    }
}