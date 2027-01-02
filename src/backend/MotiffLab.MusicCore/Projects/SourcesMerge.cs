using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// How two copies of one piece's originals and Notes become one (decision record 0030, section 5; 0026 S8, S9): a removal
/// travels as its tombstone, Notes merge by id, and corrections inside the same Notes merge note by note. With the copy
/// both last agreed on (the base), a deletion on one side goes through; without it, the merge is a union with no
/// deletions (0026 S4), so an undone correction or removed Notes still on the other copy come back.
/// </summary>
internal static class SourcesMerge
{
    /// <summary>
    /// <paramref name="project"/> with the tombstones of both copies (its own first, then those of <paramref name="other"/>
    /// it has none for). A tombstone wins over a live description of the same original (by fingerprint, else by id)
    /// unless that copy added or held it again after the removal, which revives it: then the tombstone goes. A recording
    /// <paramref name="project"/> itself had removed, revived by the other copy's description laid over its own, takes the
    /// segments and sound its tombstone kept (version 24): they are this copy's work on it, which the merge then compares
    /// with the other's; left on the dropped tombstone they would read as removed here.
    /// </summary>
    public static Project WithTombstones(Project project, IReadOnlyList<RemovedOriginal> other)
    {
        IReadOnlyList<RemovedOriginal> own = project.Sources.Removed;
        List<RemovedOriginal> all = [.. own];
        all.AddRange(other.Where(tombstone => !all.Any(each => each.Original.Id == tombstone.Original.Id)));
        List<RemovedOriginal> kept = [];
        foreach (RemovedOriginal tombstone in all)
        {
            PieceOriginal? live = project.Originals.FirstOrDefault(original => Same(original, tombstone.Original));
            if (live is not null && Revives(live, tombstone))
            {
                project = own.Contains(tombstone) ? project.WithRecordingBack(live, tombstone) : project;
                continue;
            }

            project = live is null ? project : OriginalOperations.Gone(project, live.Id);
            kept.Add(tombstone);
        }

        return kept.SequenceEqual(project.Sources.Removed) ? project : project with { Sources = project.Sources with { Removed = kept } };
    }

    private static bool Same(PieceOriginal live, PieceOriginal removed) =>
        live.Sha256 is { } sha && removed.Sha256 is not null ? removed.Matches(sha) : live.Id == removed.Id;

    private static bool Revives(PieceOriginal live, RemovedOriginal tombstone) =>
        live.AddedAt > tombstone.At || live.Held.Any(mark => mark.At > tombstone.At);

    /// <summary>
    /// The copy that won (<paramref name="winner"/>) with what only the other copy (<paramref name="loser"/>) has of the
    /// piece's Notes: its tombstones; the other Notes and compared versions it added, by id; and its corrections of notes the
    /// winner did not correct, in the working notes and in other Notes alike, while both are the same Notes with the same
    /// music (S9 and its source guard). A correction of the same note on both sides is a conflict the winner's side takes;
    /// the loser's stays in the copy kept beside. Each such conflict is recorded (<see cref="MergeConflict"/>): a note's
    /// corrections ("notes.edits", the note), all of the loser's when its notes are others (no id), a Notes' music, name,
    /// file name or marks ("notes", "notes.name", "notes.fileName", "notes.marks"), a version ("notes.performance") and a
    /// draft ("workspace.drafts").
    /// </summary>
    public static MergedProject Merged(Project winner, Project loser, Project? @base)
    {
        List<MergeConflict> conflicts = [];
        Project merged = WithTombstones(winner, loser.Sources.Removed);
        bool sameBase = @base is not null && @base.NotesId == merged.NotesId && @base.Source.AsSpan().SequenceEqual(merged.Source);
        if (merged.HasNotes && merged.NotesId == loser.NotesId && merged.Source.AsSpan().SequenceEqual(loser.Source))
        {
            NoteEditLog edits = Edits(merged.Edits, loser.Edits, sameBase ? @base!.Edits : null, conflicts);
            merged = edits.Equals(merged.Edits) ? merged : merged with { Edits = edits };
            merged = merged with { Layout = Layout((merged.Layout, merged.Transcription), (loser.Layout, loser.Transcription), sameBase ? @base!.Layout : null) };
        }
        else if (!loser.Edits.IsEmpty && !(@base is not null && @base.NotesId == loser.NotesId && @base.Source.AsSpan().SequenceEqual(loser.Source) && loser.Edits.Equals(@base.Edits)))
        {
            // S9's source guard: corrections of other notes are not put in.
            conflicts.Add(new MergeConflict("notes.edits", null));
        }

        merged = OtherNotes(merged, loser, @base, conflicts);
        return new MergedProject(Drafts(Versions(merged, loser, @base, conflicts), loser, @base, conflicts), conflicts);
    }

    /// <summary>
    /// The drafts of both copies by id, as Notes merge (decision record 0034, decision log; 0026 S8): the drafts only the
    /// other copy has come in, and one changed only on the other side since the base takes that side's. The same draft
    /// changed on both is a conflict: the winner's stands, the other's stays in the copy kept beside. With the base, a
    /// draft removed on one side since then goes; without it, it comes back.
    /// </summary>
    private static Project Drafts(Project merged, Project loser, Project? @base, List<MergeConflict> conflicts)
    {
        List<Draft> drafts = [.. merged.Drafts.Select(mine => Kept(mine, loser, @base?.FindDraft(mine.Id), conflicts)).OfType<Draft>()];
        HashSet<string> known = [.. merged.DraftIds];
        HashSet<string> inBase = @base is null ? [] : [.. @base.DraftIds];
        drafts.AddRange(loser.Drafts.Where(theirs => !known.Contains(theirs.Id) && !inBase.Contains(theirs.Id)));
        return drafts.SequenceEqual(merged.Drafts) ? merged : merged with { Drafts = drafts };
    }

    /// <summary>
    /// The winner's draft <paramref name="mine"/> as the merge keeps it: null when the other copy removed it since the base
    /// (<paramref name="before"/>), the other's when only that changed, joined when both changed a guitar draft's strings
    /// alone (<see cref="Joined"/>), else the winner's, a conflict recorded when both changed it.
    /// </summary>
    private static Draft? Kept(Draft mine, Project loser, Draft? before, List<MergeConflict> conflicts)
    {
        Draft? theirs = loser.FindDraft(mine.Id);
        bool unchanged = before is not null && DraftsCodec.Same(before, mine);
        if (theirs is null && unchanged && !Project.UnknownIds(loser.Unknown, Project.DraftsList).Contains(mine.Id, StringComparer.Ordinal))
        {
            return null;
        }

        bool both = theirs is not null && !unchanged && Changed(mine, theirs, before);
        Draft? joined = both && before is not null ? Joined(mine, theirs!, before) : null;
        if (both && joined is null)
        {
            conflicts.Add(new MergeConflict(MergeRules.DraftsPath, mine.Id));
        }

        return joined ?? (theirs is not null && unchanged ? theirs : mine);
    }

    /// <summary>
    /// A guitar draft both copies changed since the base by «другая струна» alone (version 1.9, decision record 0038, section
    /// 8), each on other notes: the base's journal with the steps of both, the winner's (<paramref name="mine"/>) under their
    /// numbers and the other's numbered on after them, each still playable with the notes the winner placed
    /// (<see cref="GuitarDraft.Joined"/>). Null for any other change, a note both put on a string, a step of the other's
    /// grouped as one of the winner's (undone together), or one no longer playable: the draft is then a conflict, as any
    /// draft changed on both sides.
    /// </summary>
    private static Draft? Joined(Draft mine, Draft theirs, Draft before)
    {
        IReadOnlyList<DraftString>? ours = mine.Guitar is null ? null : StringsAdded(mine, before);
        IReadOnlyList<DraftString>? others = ours is null ? null : StringsAdded(theirs, before);
        if (others is null
            || ours!.Any(step => others.Any(other => other.Note == step.Note))
            || others.Any(other => other.Group is { } group && mine.Steps.Any(step => step.Group == group)))
        {
            return null;
        }

        Draft joined = mine;
        foreach (DraftString step in others)
        {
            if (GuitarDraft.Joined(joined, step) is not { } next)
            {
                return null;
            }

            joined = next;
        }

        return joined;
    }

    /// <summary>The steps <paramref name="side"/> added to the base's journal when they are all «другая струна» and nothing else of the draft changed; else null.</summary>
    private static IReadOnlyList<DraftString>? StringsAdded(Draft side, Draft before)
    {
        DraftStep[] added = [.. side.Steps.Where(step => step.Number >= before.Next)];
        var kept = new Draft(side.Id, side.Name, side.CreatedAt, side.Places, side.Shelf, [.. side.Steps.Where(step => step.Number < before.Next)], before.Next) { Guitar = side.Guitar, Given = side.Given };
        return added.All(static step => step is DraftString) && DraftsCodec.Same(kept, before) ? [.. added.Cast<DraftString>()] : null;
    }

    /// <summary>Whether the other copy's draft differs from this one's and from the base's: changed there too.</summary>
    private static bool Changed(Draft mine, Draft theirs, Draft? before) =>
        !DraftsCodec.Same(mine, theirs) && !(before is not null && DraftsCodec.Same(before, theirs));

    private static Project OtherNotes(Project merged, Project loser, Project? @base, List<MergeConflict> conflicts)
    {
        List<OtherNotes> notes = [];
        List<string> removed = [];
        HashSet<string> marked = NewlyMarked(merged, loser, @base);
        foreach (OtherNotes mine in merged.Sources.Notes)
        {
            OtherNotes? theirs = loser.Sources.Notes.FirstOrDefault(each => each.Id == mine.Id);
            OtherNotes? before = @base?.Sources.Notes.FirstOrDefault(each => each.Id == mine.Id);
            if (theirs is null)
            {
                // Removed on the other side since the base, and not changed here, they go; else they stay, also when a chord,
                // a key or a section the musician set on them since waits with them.
                bool waitedFor = merged.OwnReading.Waiting.Except(@base?.OwnReading.Waiting ?? []).Any(word => word.Home!.Notes == mine.Id) || marked.Contains(mine.Id);
                if (before is not null && before.Equals(mine) && loser.NotesId != mine.Id && !waitedFor)
                {
                    removed.Add(mine.Id);
                }

                notes.Add(mine);
                continue;
            }

            notes.Add(Both(mine, theirs, before, conflicts));
        }

        HashSet<string> known = [merged.NotesId, .. merged.OtherNotesIds(), .. merged.Performances.Select(static each => each.Id)];
        HashSet<string> inBase = @base is null ? [] : [@base.NotesId, .. @base.Sources.Notes.Select(static each => each.Id)];
        inBase.ExceptWith(marked);
        notes.AddRange(Offered(loser, marked).Where(theirs => !known.Contains(theirs.Id) && !inBase.Contains(theirs.Id)));
        if (removed.Count == 0 && notes.SequenceEqual(merged.Sources.Notes))
        {
            return merged;
        }

        Project result = merged with { Sources = merged.Sources with { Notes = notes } };
        // The motifs, variations and ideas made on Notes removed go with them.
        return removed.Aggregate(result, static (project, id) => project.DeleteNotes(id));
    }

    /// <summary>The Notes of the other copy that may come in: its other Notes, and its working ones while another musician's marks came for them.</summary>
    private static IEnumerable<OtherNotes> Offered(Project loser, HashSet<string> marked) =>
        loser.HasNotes && marked.Contains(loser.NotesId) ? loser.Sources.Notes.Append(loser.WorkingNotes()) : loser.Sources.Notes;

    /// <summary>The Notes that another musician's marks came for since the base, on either side: they stay or come back, whichever side removed them (project file 29).</summary>
    private static HashSet<string> NewlyMarked(Project merged, Project loser, Project? @base)
    {
        HashSet<string> before = [.. (@base?.Received ?? []).Select(static layer => layer.Id)];
        return [.. merged.Received.Concat(loser.Received).Where(layer => !before.Contains(layer.Id)).Select(static layer => layer.Notes).OfType<string>()];
    }

    /// <summary>
    /// Other Notes on both copies: with other music, this copy's (a conflict when the other's changed since the base); else
    /// their corrections note by note and their name, file name and marks each as <see cref="Taken"/> merges it, their layout as <see cref="Layout"/> does.
    /// </summary>
    private static OtherNotes Both(OtherNotes mine, OtherNotes theirs, OtherNotes? before, List<MergeConflict> conflicts)
    {
        if (!theirs.Music.AsSpan().SequenceEqual(mine.Music))
        {
            if (before is null || !before.Equals(theirs))
            {
                conflicts.Add(new MergeConflict("notes", mine.Id));
            }

            return mine;
        }

        bool sameBase = before is not null && before.Music.AsSpan().SequenceEqual(mine.Music);
        return mine with
        {
            Edits = Edits(mine.Edits, theirs.Edits, sameBase ? before!.Edits : null, conflicts),
            Name = Taken("notes.name", mine.Id, mine.Name, theirs.Name, before is null ? null : new(before.Name), conflicts),
            FileName = Taken("notes.fileName", mine.Id, mine.FileName, theirs.FileName, before is null ? null : new(before.FileName), conflicts),
            Layout = Layout((mine.Layout, mine.Transcription), (theirs.Layout, theirs.Transcription), sameBase ? before!.Layout : null),
            Marks = Taken("notes.marks", mine.Id, mine.Marks, theirs.Marks, before is null ? null : new(before.Marks), conflicts),
        };
    }

    /// <summary>The layout of the same notes merged (<see cref="PieceLayout.Merged"/>); this side's when the two write a recording in other bars, where the other's lines stand elsewhere.</summary>
    private static PieceLayout? Layout((PieceLayout? Layout, TranscriptionOrigin? Heard) mine, (PieceLayout? Layout, TranscriptionOrigin? Heard) theirs, PieceLayout? before) =>
        Equals(mine.Heard?.Bars, theirs.Heard?.Bars) ? PieceLayout.Merged(mine.Layout, theirs.Layout, before) : mine.Layout;

    /// <summary>A field of one entity merged: the other side's when only it changed since the base, else this side's, a conflict when both changed it.</summary>
    private static T Taken<T>(string where, string id, T mine, T theirs, Box<T>? before, List<MergeConflict> conflicts)
    {
        if (EqualityComparer<T>.Default.Equals(mine, theirs) || (before is not null && EqualityComparer<T>.Default.Equals(theirs, before.Value)))
        {
            return mine;
        }

        if (before is not null && EqualityComparer<T>.Default.Equals(mine, before.Value))
        {
            return theirs;
        }

        conflicts.Add(new MergeConflict(where, id));
        return mine;
    }

    /// <summary>A base's value, which may itself be null.</summary>
    private sealed record Box<T>(T Value);

    private static Project Versions(Project merged, Project loser, Project? @base, List<MergeConflict> conflicts)
    {
        foreach (SavedPerformance theirs in loser.Performances)
        {
            if (merged.FindPerformance(theirs.Id) is { } mine && !mine.Equals(theirs) && !theirs.Equals(@base?.FindPerformance(theirs.Id)) && !mine.Equals(@base?.FindPerformance(theirs.Id)))
            {
                conflicts.Add(new MergeConflict("notes.performance", theirs.Id));
            }
        }

        HashSet<string> inBase = @base is null ? [] : [.. @base.Performances.Select(static each => each.Id)];
        HashSet<string> known = [merged.NotesId, .. merged.OtherNotesIds(), .. merged.Performances.Select(static each => each.Id)];
        foreach (SavedPerformance theirs in loser.Performances.Where(theirs => !known.Contains(theirs.Id) && !inBase.Contains(theirs.Id)))
        {
            merged = merged.AddPerformance(theirs);
        }

        if (@base is null)
        {
            return merged;
        }

        // A version removed on the other side since the base, and not changed here, goes.
        foreach (SavedPerformance mine in merged.Performances.Where(mine => loser.FindPerformance(mine.Id) is null && mine.Equals(@base.FindPerformance(mine.Id))).ToList())
        {
            merged = merged.RemovePerformance(mine.Id);
        }

        return merged;
    }

    /// <summary>
    /// Two logs of corrections of the same notes as one (0026 S9), note by note: the same corrections on both sides stay; a
    /// note corrected on one side only (since the base, when there is one) takes that side's; a note corrected differently
    /// on both is a conflict, and the winner's stand, unless with no base one side only goes further than the other. The
    /// winner's corrections come first in their order, then the other side's, in theirs.
    /// </summary>
    private static NoteEditLog Edits(NoteEditLog winner, NoteEditLog loser, NoteEditLog? @base, List<MergeConflict> conflicts)
    {
        if (winner.Equals(loser))
        {
            return winner;
        }

        Dictionary<string, bool> fromLoser = new(StringComparer.Ordinal);
        foreach (string id in winner.EditedIds.Concat(loser.EditedIds).Distinct(StringComparer.Ordinal))
        {
            fromLoser[id] = TakesLoser(Of(winner, id), Of(loser, id), @base is null ? null : Of(@base, id));
            if (!fromLoser[id] && !Held(Of(winner, id), Of(loser, id), @base is null ? null : Of(@base, id)))
            {
                conflicts.Add(new MergeConflict("notes.edits", id));
            }
        }

        return new NoteEditLog([.. winner.Edits.Where(edit => !fromLoser[edit.NoteId]), .. loser.Edits.Where(edit => fromLoser[edit.NoteId])]);
    }

    /// <summary>Whether the winner's corrections of a note hold the loser's: the same, or the loser left them as the base had them, or (no base) the winner goes further along them.</summary>
    private static bool Held(List<NoteEdit> winner, List<NoteEdit> loser, List<NoteEdit>? @base) =>
        winner.SequenceEqual(loser) || (@base is not null ? loser.SequenceEqual(@base) : winner.Count > loser.Count && winner.Take(loser.Count).SequenceEqual(loser));

    private static List<NoteEdit> Of(NoteEditLog log, string id) => [.. log.Edits.Where(edit => edit.NoteId == id)];

    private static bool TakesLoser(List<NoteEdit> winner, List<NoteEdit> loser, List<NoteEdit>? @base)
    {
        if (winner.SequenceEqual(loser))
        {
            return false;
        }

        if (@base is not null)
        {
            // Only the other side changed the note since the base.
            return winner.SequenceEqual(@base);
        }

        // No base: a union with no deletions, so the side that goes further along the same corrections wins.
        return loser.Count > winner.Count && loser.Take(winner.Count).SequenceEqual(winner);
    }
}