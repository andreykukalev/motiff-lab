using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A project as it is saved on the device and in an exported file (S1-P1): one source file and
/// what the player made from it. Notes are not stored; they come from importing the source again,
/// which is deterministic, so a saved project reopens exactly as it was (AC-S1-20).
/// </summary>
/// <remarks>
/// Motifs and variations are stored as the choices that made them: a motif's range, filter and note
/// ids, and a variation's operation, parameters and Keep choices. Corrections of imported notes are
/// stored as the edit log (S1-I7), applied to the notes on every open. Timing layers join the format with
/// rhythm restoration (#27). Times are passed in, never read from a clock, so building a project is pure.
/// What the player kept about a phrase is stored as observations (#78), each variation as its steps.
/// Version 12 (0018) adds what the redesign keeps with the piece: the marks, the bookmarks and their
/// categories, the resume points that replace the sessions of 0012, the Check flags and the piece's
/// settings overrides.
/// </remarks>
/// <param name="Id">Stable for the life of the project, for example "p_3f9c…".</param>
/// <param name="Source">The imported file's bytes, exactly as picked.</param>
public sealed partial record Project(
    string Id,
    string FileName,
    byte[] Source,
    DateTimeOffset CreatedAt,
    DateTimeOffset LastOpened,
    IReadOnlyList<SavedMotif> Motifs,
    IReadOnlyList<SavedVariation> Variations)
{
    /// <summary>
    /// The entities of the file this build cannot read (S6, the tolerant reader), kept to be written back unchanged; the
    /// marks keep their own in <see cref="Marks.Unknown"/> and <see cref="DocumentMarks.Unknown"/>. Empty for a project
    /// this build made or a file it reads whole.
    /// </summary>
    public IReadOnlyList<UnknownEntity> Unknown { get; init; } = [];

    /// <summary>
    /// Set when the project was read from a file of a later version whose "minReader" lets this build read it (0026 S6,
    /// #315): it opens read-only, is never kept (<see cref="ProjectFile.Save"/>) and is written again only with its own
    /// version and "minReader"; null for a file this build may save.
    /// </summary>
    public NewerFile? Newer { get; init; }

    /// <summary>
    /// The ids the project was known by before, oldest first (version 18, "formerIds"): a numbered id it was re-keyed from
    /// (<see cref="ProjectIds.Rekeyed"/>, #317), so what names the piece by it (another piece's draft, the sync) can follow it.
    /// </summary>
    public IReadOnlyList<string> FormerIds { get; init; } = [];

    /// <summary>Whether the project opens read-only: read from a later version (<see cref="Newer"/>).</summary>
    public bool IsReadOnly => Newer is not null;

    /// <summary>The player's corrections of the imported notes, oldest first (S1-I7).</summary>
    public NoteEditLog Edits { get; init; } = NoteEditLog.Empty;

    /// <summary>The musician's own phrases and their parts (decision record 0043): the only phrases the piece has; none are found for them.</summary>
    public OwnPhrases Phrases { get; init; } = OwnPhrases.None;

    /// <summary>
    /// The chords, keys and sections the musician set where the app read the piece otherwise or could not (project file 26,
    /// decision record 0046), changed only by them. None in a file that has no "ownReading".
    /// </summary>
    internal OwnReading OwnReading { get; init; } = OwnReading.None;

    /// <summary>
    /// The labels of приёмы the musician put on places of the piece (project file 25, decision record 0044), one entry to a
    /// place and name, in the order of <see cref="PlaceLabels.Ordered"/>; changed only by them (<see cref="PlaceLabels"/>).
    /// None in a file that has no "labels".
    /// </summary>
    public IReadOnlyList<PlaceLabel> Labels { get; init; } = [];

    /// <summary>
    /// The phrasing a file before version 25 held, as JSON, kept for a way back (decision record 0043): its "phrases" as
    /// they were (the boundaries set and taken away at each level, the anchors) and the anchor each idea and resume point
    /// named. Never read by the app; null for a piece that had none.
    /// </summary>
    public string? PhrasesBefore25 { get; init; }

    /// <summary>Set when the source was read from a photo or PDF by sheet music recognition (0011); null for a file the player imported.</summary>
    public ScanOrigin? Scan { get; init; }

    /// <summary>Set when the source was heard in an audio or video recording by transcription (0014); null otherwise.</summary>
    public Import.Transcription.TranscriptionOrigin? Transcription { get; init; }

    /// <summary>
    /// The printed piece as the player added it, a PDF, shown exactly as it is in the "PDF" view (0023; Andrei, 2026-11-04);
    /// null for a piece that came as notes. A piece with a document and no source has no notes yet.
    /// </summary>
    public byte[]? Document { get; init; }

    /// <summary>The player's ink and bookmarks on the PDF's pages (0023), kept apart from the marks on the notes.</summary>
    public DocumentMarks DocumentMarks { get; init; } = DocumentMarks.Empty;

    /// <summary>
    /// For a piece with a PDF and notes, where each of the PDF's pages starts in the notes (0023; testing item 16): read from
    /// the PDF (<see cref="Recognised"/>), or added beside the notes (<see cref="WithDocument"/>); null otherwise.
    /// </summary>
    public PageMap? DocumentPages { get; init; }

    /// <summary>
    /// The lines and pages the notes stand on (project file 27, decision record 0047), as they were written down; null while
    /// they are not (<see cref="PieceLayout.Of"/> says which the notes take then).
    /// </summary>
    public PieceLayout? Layout { get; init; }

    /// <summary>
    /// For notes read from a PDF piece into a separate piece, as between 2026-11-05 and 2026-11-07, that piece and where its
    /// pages start in these notes (0023); null otherwise. Nothing new is written that way.
    /// </summary>
    public ReadFromPdf? ReadFrom { get; init; }

    /// <summary>
    /// Where the piece is inside the collection it was made from (version 0.4, «Пьесы в файле», within version 15): the
    /// collection's original and the pages or the stretch of the recording; null for a piece of its own.
    /// </summary>
    public PartOf? PartOf { get; init; }

    /// <summary>
    /// Whether the player turned the corrections off for this piece (version 0.5, «Мои правки: вкл / выкл», within version
    /// 15): the piece opens with the notes as imported, its edit log kept. A build before 0.5 opens it with the corrections
    /// on and drops the field when it writes the file.
    /// </summary>
    public bool EditsOff { get; init; }

    /// <summary>
    /// The tempo the player set for the piece, in quarter notes a minute (version 0.5.4, #511 section 17, within version
    /// 15), such as "♩ = 92" from the printed notes when the scan could not read it: the piece plays and is marked at it
    /// from its start (<see cref="Playback.PlayerTempo"/>); null to play as the piece states. A build before 0.5.4 plays
    /// the piece as it states and drops the field when it writes the file.
    /// </summary>
    public int? PlayerTempo { get; init; }

    /// <summary>
    /// The «Размер нот» step an earlier version kept for the piece (project file 19, <see cref="Projects.LargerNotes"/>), 0 for
    /// none; only read since 1.28, and gone once the piece's lines are written down, unless they are «Как сейчас» (<see cref="Layout"/>).
    /// </summary>
    public int LargerNotes { get; init; }

    /// <summary>The title, composer and tags the player set in the library (version 0.2); none until they set one.</summary>
    public PieceMetadata Metadata { get; init; } = PieceMetadata.None;

    /// <summary>The title, composer and tags a card shows, and where each comes from: the player, the file or its name.</summary>
    public PieceDetails Details => PieceDetails.Of(this);

    /// <summary>Whether the piece has notes: a source to import. A PDF added as it is has none until it is recognised.</summary>
    public bool HasNotes => Source.Length > 0;

    /// <summary>A new project for a file the player just imported, with nothing made from it yet.</summary>
    public static Project Create(string id, string fileName, byte[] source, DateTimeOffset now) =>
        new(id, fileName, source, now, now, [], []);

    /// <summary>A new project for a PDF the player added to read as it is: the document and no notes (0023).</summary>
    /// <exception cref="ArgumentException">The bytes are not a PDF.</exception>
    public static Project CreateDocument(string id, string fileName, byte[] pdf, DateTimeOffset now)
    {
        ArgumentNullException.ThrowIfNull(pdf);
        if (!PdfDocument.IsPdf(pdf))
        {
            throw new ArgumentException("The file is not a PDF.", nameof(pdf));
        }

        return new Project(id, fileName, [], now, now, [], []) { Document = pdf }.Fingerprinted();
    }

    /// <summary>
    /// The PDF piece with the notes the scan read from its pages (0011, 0023; testing item 16, Andrei, 2026-11-06: "the PDF
    /// is available right inside the piece"): the MusicXML becomes its source, named after the PDF, and the PDF, its marks
    /// and its bookmarks stay exactly as they were, for the "PDF" view beside the "Notes" one in the same piece. With
    /// <paramref name="reports"/>, the scan server's report on each page of the notes (its <c>X-Page-Report</c>, version
    /// 0.4), kept by the scan (<see cref="ScanOrigin.Pages"/>) numbered by their place in the notes, so its check
    /// (<see cref="ScanOrigin.CheckOf"/>) counts each page's quality on every open; the caller raises the Check flags from it.
    /// </summary>
    /// <exception cref="InvalidOperationException">The piece is not a PDF with no notes yet.</exception>
    /// <exception cref="ArgumentException">No notes, or not one report per page of the notes (<see cref="PageReport.ForScore"/>).</exception>
    public Project Recognised(byte[] musicXml, string engine, PageMap pages, DateTimeOffset? at = null, IReadOnlyList<PageReport>? reports = null)
    {
        ArgumentNullException.ThrowIfNull(musicXml);
        ArgumentNullException.ThrowIfNull(pages);
        if (Document is null || HasNotes)
        {
            throw new InvalidOperationException("Only a PDF with no notes yet is recognised into its own piece.");
        }

        if (musicXml.Length == 0)
        {
            throw new ArgumentException("The scan read no notes.", nameof(musicXml));
        }

        return this with
        {
            FileName = Path.ChangeExtension(FileName, ".musicxml"),
            Source = musicXml,
            Scan = ScanOrigin.Read(engine) with { From = PieceOriginal.DocumentId, At = at, Pages = reports is null ? [] : PageReport.ForScore(reports, musicXml) },
            DocumentPages = pages,
        };
    }

    /// <summary>
    /// The piece with a PDF of it kept inside it, to read as it is in the "PDF" view (testing item 16: one piece, many
    /// sources). The pages are linked to the bars roughly, <paramref name="pages"/> when the PDF's notes were read and lined
    /// up, else the bars shared evenly. A PDF kept before is replaced, and its marks with it; Notes read from it keep its
    /// fingerprint (version 16), so they show the file changed.
    /// </summary>
    /// <exception cref="ArgumentException">The bytes are not a PDF.</exception>
    /// <exception cref="InvalidOperationException">The piece has no notes: it is a PDF piece already.</exception>
    public Project WithDocument(byte[] pdf, PageMap pages)
    {
        ArgumentNullException.ThrowIfNull(pdf);
        ArgumentNullException.ThrowIfNull(pages);
        if (!PdfDocument.IsPdf(pdf))
        {
            throw new ArgumentException("The file is not a PDF.", nameof(pdf));
        }

        if (!HasNotes)
        {
            throw new InvalidOperationException("A PDF piece has its PDF already.");
        }

        bool same = Document is { } kept && kept.AsSpan().SequenceEqual(pdf);
        // Version 16 (0030, section 4): the Notes keep the fingerprint of the PDF they were read from, so another PDF in its
        // place shows them as "file changed" instead of taking them over.
        Project changed = (same ? this : Fingerprinted().WithProvenanceKept()) with
        {
            Document = pdf,
            DocumentPages = pages,
            DocumentMarks = same ? DocumentMarks : DocumentMarks.Empty,
            ReadFrom = null,
            KeptOriginals = same ? KeptOriginals : [.. KeptOriginals.Where(static original => original.Id != PieceOriginal.DocumentId)],
        };
        return changed.Fingerprinted();
    }

    /// <summary>
    /// The copy saved online (0014): the notes and everything made from them, without the PDF, which can run to tens of
    /// megabytes and stays on the device. The originals' descriptions go with it (version 0.3), so another device shows
    /// where the PDF is, and so do the marks on the PDF's pages (version 0.4; Andrei, 2026-11-12), so another device that
    /// has the same PDF shows them. A piece that is only a PDF goes online too (version 0.5; Andrei, 2026-11-12, amending
    /// 0026 C3): its title, composer, tags, playlists, the PDF's description with its fingerprint and the page marks,
    /// without the PDF, so another device lists it and opens it once the same file is linked there. Never null since 0.5.
    /// </summary>
    /// <remarks>The bytes of the other originals kept in the file (version 16) stay on the device as the PDF does.</remarks>
    public Project? ForOnline()
    {
        Project copy = Sources.Data.Count == 0 ? this : this with { Sources = Sources with { Data = SourcesLayer.None.Data } };
        return copy.Document is null ? copy : WithoutDocument(copy.HasNotes ? copy : copy.Fingerprinted());
    }

    /// <summary>
    /// Whether <paramref name="device"/> writes the marks on the PDF's pages (version 0.4; Andrei, 2026-11-12: only a
    /// device that has the PDF writes them): it has the PDF, and it is the iPad, or the iPad does not hold the PDF. So the
    /// marks are written by the iPads that hold it; another device that has the same PDF shows them as the online copy brings
    /// them, read only.
    /// With no device named, a device that has the PDF writes them, as before.
    /// </summary>
    public bool WritesDocumentMarks(HoldingDevice? device) =>
        Document is not null
        && (device != HoldingDevice.Web || FindOriginal(PieceOriginal.DocumentId) is not { } pdf || !pdf.IsHeldBy(HoldingDevice.Ipad));

    /// <summary>The PDF's file name: the piece's, as a PDF.</summary>
    public string DocumentFileName => Path.ChangeExtension(FileName, PdfDocument.Extension);

    /// <summary>The row on the projects screen (N1).</summary>
    public ProjectSummary Summary => new(Id, FileName, Motifs.Count, Variations.Count, LastOpened, ResumePoints.Count, Observations.Count)
    {
        Origin = IsOnlyRecording ? PieceOrigin.Audio : !HasNotes ? PieceOrigin.Pdf : Scan is not null ? PieceOrigin.Scan : Transcription is not null ? PieceOrigin.Recording : PieceOrigin.File,
        CheckBars = OpenChecks.Select(flag => flag.Bar).Distinct().Count(),
        ReadFrom = ReadFrom?.ProjectId,
        Details = Details,
        Originals = OriginalSummaries,
        Part = FindOriginal(PartOf?.Original ?? PieceParts.OriginalId) is { } collection ? new PartSummary(collection, PartOf) : null,
        Latest = RecentResumePoints.FirstOrDefault() is { } latest
            ? new ResumeSummary(latest.Id, latest.Name, latest.At.Value, latest.Passage?.Span.Onset.Value, latest.Passage?.Span.End.Value, latest.LastActive)
            : null,
    };

    /// <summary>The marks the player made on the piece (0018, section 5): ink, margin notes, highlights and fingering.</summary>
    public Marks Marks { get; init; } = Marks.Empty;

    /// <summary>The project with its marks changed by <paramref name="change"/>.</summary>
    public Project ChangeMarks(Func<Marks, Marks> change)
    {
        ArgumentNullException.ThrowIfNull(change);
        return this with { Marks = change(Marks) };
    }

    /// <summary>Whether the notes differ from the imported ones: corrections, bars taken from a performance, or an assembly applied.</summary>
    public bool ChangesNotes => !Edits.IsEmpty || TakenBars.Any() || Assembly.Applied is not null;

    /// <summary>The ids of the unknown entities of a list, so a new id never takes one (S6).</summary>
    internal static IEnumerable<string> UnknownIds(IEnumerable<UnknownEntity> unknown, string list) =>
        unknown.Where(entity => entity.List == list && entity.Id is not null).Select(entity => entity.Id!);
}