using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The operations on a piece's Notes (decision record 0030, section 4): recognise again beside the notes there are, remove
/// Notes, and make other Notes the working ones (Andrei, 2026-11-14, amending section 1); <see cref="OriginalOperations"/>
/// for the originals. Each is pure: the same piece and arguments give the same piece.
/// </summary>
internal static class NotesOperations
{
    /// <summary>
    /// The piece without the Notes <paramref name="id"/> (0030, section 4): other Notes or a compared version, with their
    /// corrections, the motifs, variations and ideas made on them while they were working, and the musician's chords, keys and
    /// sections and other musicians' marks that wait with them; the originals stay.
    /// </summary>
    /// <exception cref="KeyNotFoundException">The piece has no Notes with the id.</exception>
    /// <exception cref="InvalidOperationException">They are the working notes.</exception>
    public static Project DeleteNotes(this Project project, string id)
    {
        ArgumentNullException.ThrowIfNull(project);
        if (project.HasNotes && id == project.NotesId)
        {
            throw new InvalidOperationException("The working notes cannot be removed while they are working.");
        }

        Project left;
        if (project.Sources.Notes.Any(notes => notes.Id == id))
        {
            left = project with { Sources = project.Sources with { Notes = [.. project.Sources.Notes.Where(notes => notes.Id != id)] } };
        }
        else if (project.FindPerformance(id) is not null)
        {
            // The version's recording or MIDI file stays an original of the piece.
            PieceOriginal? original = project.FindOriginal(id);
            left = project.RemovePerformance(id);
            left = original is null ? left : left.WithOriginal(original);
        }
        else
        {
            throw new KeyNotFoundException($"There are no Notes {id}.");
        }

        HashSet<string> motifs = [.. left.Motifs.Where(motif => motif.Notes == id).Select(static motif => motif.Id)];
        return left with
        {
            HiddenViews = [.. left.HiddenViews.Where(view => view != id)],
            Motifs = [.. left.Motifs.Where(motif => !motifs.Contains(motif.Id))],
            Variations = [.. left.Variations.Where(variation => !motifs.Contains(variation.MotifId))],
            Observations = [.. left.Observations.Where(observation => observation.Notes != id)],
            OwnReading = left.OwnReading.WithoutNotes(gone => gone == id),
            Received = [.. left.Received.Select(layer => layer.Notes == id ? layer.WithoutNotes() : layer).OfType<ReceivedMarks>()],
            UnknownFields = OriginalOperations.Without(left.UnknownFields, ProjectFile.NotesPath + id),
        };
    }

    /// <summary>
    /// The piece with the notes a scan read again from one of its PDFs (0030, section 4: another engine, other parameters)
    /// as other Notes beside the working ones, which keep their corrections; the scan server's page reports go with them as
    /// with <see cref="Project.Recognised(byte[], string, PageMap, DateTimeOffset?, IReadOnlyList{PageReport}?)"/>. Where the
    /// pages start in them is kept for the first PDF only, as the piece's PDF view reads it. They stand on the lines of
    /// <paramref name="layout"/> (<see cref="PieceLayout.OfReading"/>).
    /// </summary>
    /// <exception cref="InvalidOperationException">The piece has no working notes yet: it is recognised into them instead.</exception>
    /// <exception cref="KeyNotFoundException">No original has the id.</exception>
    /// <exception cref="ArgumentException">No notes, or not one report per page of the notes.</exception>
    public static Project RecognisedAgain(this Project project, string original, byte[] musicXml, string engine, PageMap? pages, DateTimeOffset at, IdSource ids, IReadOnlyList<PageReport>? reports = null, PieceLayout? layout = null)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(musicXml);
        if (!project.HasNotes)
        {
            throw new InvalidOperationException("A piece with no notes yet is recognised into its working notes.");
        }

        PieceOriginal read = project.FindOriginal(original) ?? throw new KeyNotFoundException($"There is no original {original}.");
        if (musicXml.Length == 0)
        {
            throw new ArgumentException("The scan read no notes.", nameof(musicXml));
        }

        string id = project.NextNotesId(ids);
        var provenance = new NotesProvenance(NotesProvenance.PdfRecognition) { From = [new ProvenanceSource(read.Id) { Sha256 = read.Sha256 }], Engine = engine, At = at };
        var notes = new OtherNotes(id, Path.ChangeExtension(project.FileName, ".musicxml"), musicXml, provenance)
        {
            Check = null,
            Scan = ScanOrigin.Read(engine) with { From = read.Id, At = at, Pages = reports is null ? [] : PageReport.ForScore(reports, musicXml) },
            Pages = read.Id == PieceOriginal.DocumentId ? pages : null,
            Layout = layout,
        };
        return project.AddNotes(notes);
    }

    /// <summary>
    /// The piece with the notes a transcription heard in one of its recordings (0030, section 4, «Распознать» on a recording
    /// already added): with <paramref name="stretch"/>, the part of it sent («Что распознать»), in milliseconds from its
    /// start. A piece with no notes yet takes them as its working notes; otherwise they are other Notes beside the working
    /// ones, which keep their corrections. Marked heard by <paramref name="origin"/>, with the Check flags it raises.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No original has the id.</exception>
    /// <exception cref="ArgumentException">The original is not a recording, or no notes were heard.</exception>
    internal static NotesReadAgain HeardFrom(this Project project, string original, byte[] midi, TranscriptionOrigin origin, IReadOnlyList<CheckFlag> check, DateTimeOffset at, IdSource ids, (long From, long To)? stretch = null)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(midi);
        ArgumentNullException.ThrowIfNull(origin);
        PieceOriginal heard = project.FindOriginal(original) ?? throw new KeyNotFoundException($"There is no original {original}.");
        if (heard.Kind != OriginalKind.Audio || midi.Length == 0)
        {
            throw new ArgumentException(midi.Length == 0 ? "No notes were heard." : $"{original} is not a recording.", nameof(original));
        }

        TranscriptionOrigin from = origin with { From = heard.Id, At = at };
        var provenance = new NotesProvenance(NotesProvenance.AudioRecognition)
        {
            From = [new ProvenanceSource(heard.Id) { Sha256 = heard.Sha256, Milliseconds = stretch }],
            Engine = origin.Engine,
            At = at,
        };
        string fileName = Path.ChangeExtension(project.FileName, ".mid");
        if (!project.HasNotes && project.WaitedFor() is null)
        {
            return new NotesReadAgain(project with { FileName = fileName, Source = midi, Transcription = from, Check = [.. check], KeptProvenance = provenance, DocumentPages = null }, null, null);
        }

        var notes = new OtherNotes(project.NextNotesId(ids), fileName, midi, provenance) { Transcription = from, Check = [.. check] };
        return project.HasNotes ? new NotesReadAgain(project.AddNotes(notes), null, null) : project.ReadAgain(notes);
    }

    /// <summary>The piece with other Notes added at the end of its Notes.</summary>
    /// <exception cref="ArgumentException">The piece has Notes with the id already.</exception>
    public static Project AddNotes(this Project project, OtherNotes notes)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(notes);
        bool taken = (project.HasNotes && notes.Id == project.NotesId) || project.OtherNotesIds().Contains(notes.Id, StringComparer.Ordinal) || project.FindPerformance(notes.Id) is not null;
        return taken
            ? throw new ArgumentException($"The piece has Notes {notes.Id} already.", nameof(notes))
            : project with { Sources = project.Sources with { Notes = [.. project.Sources.Notes, notes] } };
    }

    /// <summary>
    /// A new Notes id from <paramref name="ids"/> that the piece's Notes do not use, the working ones, the other ones and
    /// the removed ones and those kept unknown: numbered, "n_" and one more than the highest number, as the first is "n_1".
    /// </summary>
    public static string NextNotesId(this Project project, IdSource ids)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(ids);
        return ids.Next("n_", [project.NotesId, .. project.OtherNotesIds()], digits: 1);
    }

    /// <summary>The ids of the piece's Notes beside the working ones and the versions compared: the other ones, the removed ones and those kept unknown.</summary>
    internal static IEnumerable<string> OtherNotesIds(this Project project) =>
        [.. project.Sources.Notes.Select(static notes => notes.Id), .. project.Sources.RemovedNotes.Select(static removed => removed.Notes.Id), .. Project.UnknownIds(project.Unknown, "notes")];

    /// <summary>
    /// The piece with other Notes made the working notes (Andrei, 2026-11-14: «Сделать рабочими» on the iPad, amending
    /// 0030, section 1): the working notes until now stay as other Notes with everything that is theirs (corrections, Check
    /// flags, scan or transcription, page map, layout), so they can be made working again with nothing lost. The work kept in ticks
    /// with the piece, phrases, bookmarks, resume points, ideas without a variation and the versions compared, follows the music into the new working
    /// notes by bars (<see cref="FollowedWork"/>, v1.5 c-11b), told by <paramref name="followed"/>; the marks on the score
    /// stay with the notes they were drawn on (sources sheet, 2026-11-14). Motifs, their
    /// variations and kept variations are made on particular notes: those of the notes until now wait with them, kept in the
    /// file and hidden while the piece opens, and those of the Notes made working come back. The Check flags of the
    /// comparisons with versions stay with the piece, at their bars now. The piece's title and name stay; only the music's kind (MusicXML or
    /// MIDI) follows the new working notes. Where the working notes were removed, the work follows from those, which stay removed.
    /// </summary>
    /// <param name="followed">What of the work followed the music; null when there was none, or either notes do not open and it stays in its ticks.</param>
    /// <exception cref="KeyNotFoundException">The piece has no other Notes with the id (a compared version is made the working notes through the assembly).</exception>
    /// <exception cref="InvalidOperationException">Bars are taken from versions into the working notes or an assembly is applied: undo them first.</exception>
    public static Project MakeWorking(this Project project, string id, out FollowedWork? followed)
    {
        ArgumentNullException.ThrowIfNull(project);
        RemovedNotes? removed = project.WaitedFor();
        Project was = removed is null ? project : project.WithNotesBack(removed.Notes.Id);
        Project made = Swap(was, id);
        followed = FollowedWork.Of(was, made);
        made = followed?.Project ?? made;
        return removed is null ? made : made.Without(removed.Notes.Id, removed.At);
    }

    /// <summary>
    /// <see cref="MakeWorking"/> without the work following the music: the Notes swapped, the work left in its ticks; for
    /// what reads only the notes, their corrections and their transcription.
    /// </summary>
    private static Project Swap(Project project, string id)
    {
        ArgumentNullException.ThrowIfNull(project);
        OtherNotes notes = project.Sources.Notes.FirstOrDefault(each => each.Id == id) ?? throw new KeyNotFoundException($"There are no other Notes {id}.");
        if (project.TakesBars)
        {
            throw new InvalidOperationException("The working notes take bars from versions or an assembly: undo it before other Notes become the working ones.");
        }

        string was = project.NotesId;
        List<OtherNotes> others = [.. project.Sources.Notes.Where(each => each.Id != id)];
        if (project.HasNotes)
        {
            others.Add(project.WorkingNotes() with { Check = project.Check is { } check ? [.. check.Where(static flag => flag.Source != CheckSource.Performance)] : null });
        }

        return (project with { Sources = project.Sources with { Notes = others } }).Working(notes, was);
    }

    /// <summary>The working notes as other Notes keep them, with everything that is theirs.</summary>
    internal static OtherNotes WorkingNotes(this Project project) => new(project.NotesId, project.FileName, project.Source, project.WorkingProvenance)
    {
        Edits = project.Edits,
        Check = project.Check,
        Scan = project.Scan,
        Transcription = project.Transcription,
        Pages = project.DocumentPages,
        ReadFrom = project.ReadFrom,
        Layout = project.Layout,
        Marks = project.Marks,
    };

    /// <summary>Where the pages of the piece's PDF start in <paramref name="notes"/>, as the piece knows them, working, other or removed; null when it has not these notes, or no map of them.</summary>
    internal static PageMap? PagesOf(this Project project, OtherNotes notes)
    {
        bool Same(OtherNotes own) => own.Id == notes.Id && own.Music.AsSpan().SequenceEqual(notes.Music);
        return project.HasNotes && Same(project.WorkingNotes()) ? project.DocumentPages
            : project.Sources.Notes.Concat(project.Sources.RemovedNotes.Select(static removed => removed.Notes)).FirstOrDefault(Same)?.Pages;
    }

    /// <summary>
    /// The piece with <paramref name="notes"/> as its working notes in place of <paramref name="was"/>, the flags of the versions compared staying with
    /// the piece, and what was made on particular notes naming them.
    /// </summary>
    internal static Project Working(this Project project, OtherNotes notes, string was)
    {
        CheckFlag[] compared = [.. (project.Check ?? []).Where(static flag => flag.Source == CheckSource.Performance)];
        return project with
        {
            NotesId = notes.Id,
            FileName = Path.ChangeExtension(project.FileName, Path.GetExtension(notes.FileName)),
            Source = notes.Music,
            KeptProvenance = notes.Provenance,
            Edits = notes.Edits,
            Check = notes.Check is null && compared.Length == 0 ? null : [.. (notes.Check ?? []).Concat(compared).OrderBy(static flag => flag.Bar).ThenBy(static flag => flag.Reason)],
            Scan = notes.Scan,
            Transcription = notes.Transcription,
            DocumentPages = project.Document is null ? null : notes.Pages,
            ReadFrom = notes.ReadFrom,
            Layout = notes.Layout,
            Marks = notes.Marks,
            HiddenViews = [.. project.HiddenViews.Where(view => view != notes.Id)],
            Motifs = [.. project.Motifs.Select(motif => motif with { Notes = Swapped(motif.Notes, was, notes.Id) })],
            Observations = [.. project.Observations.Select(observation => observation.Variation is null ? observation : observation with { Notes = Swapped(observation.Notes, was, notes.Id) })],
        };
    }

    /// <summary>
    /// The piece as it reads with the Notes <paramref name="id"/> as its notes, only to show them (sources sheet, «Открыть»
    /// on Notes that are not working): other Notes as made working on a copy without the versions, the assembly and the
    /// player's motifs, variations and ideas; a version's MIDI as notes of their own. The piece itself does not change. With
    /// <paramref name="followWork"/>, the view shows the work kept in ticks moved onto them as «Сделать рабочими» would move it
    /// (<see cref="FollowedWork"/>, one rule; lead, 2026-11-26); without, for what reads only the notes, their corrections and
    /// their transcription (a draft's fragment, its recording), they are swapped in alone and nothing is matched.
    /// </summary>
    /// <exception cref="KeyNotFoundException">The piece has no Notes with the id.</exception>
    public static Project ViewOf(this Project project, string id, bool followWork = true)
    {
        ArgumentNullException.ThrowIfNull(project);
        if (project.HasNotes && id == project.NotesId)
        {
            return project;
        }

        if (project.FindPerformance(id) is { } version)
        {
            return Project.Create(project.Id, Path.ChangeExtension(project.FileName, ".mid"), version.Midi, project.CreatedAt) with { Metadata = project.Metadata, LastOpened = project.LastOpened };
        }

        Project bare = project with { Performances = [], Assembly = PieceAssembly.Empty, Motifs = [], Variations = [], Observations = [] };
        return (followWork ? bare.MakeWorking(id, out _) : Swap(bare, id)) with { Sources = SourcesLayer.None, KeptOriginals = project.KeptOriginals };
    }

    /// <summary>The Notes a motif or kept variation names once <paramref name="now"/> are the working notes instead of <paramref name="was"/>.</summary>
    private static string? Swapped(string? notes, string was, string now) => (notes ?? was) is var on && on == now ? null : on;
}