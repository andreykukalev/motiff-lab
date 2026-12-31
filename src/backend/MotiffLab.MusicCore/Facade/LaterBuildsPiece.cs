using System.Collections.Frozen;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// A piece a later build saved, open here read-only (<see cref="Project.IsReadOnly"/>, docs/project-file.md, "Files of a
/// later version"): it is looked at, listened to and played, and a call that would change the musician's work in it is
/// refused before anything changes, for its file is never saved here and the change would be gone with the piece.
/// </summary>
internal static class LaterBuildsPiece
{
    /// <summary>
    /// The calls refused. Not here: how the piece is shown and heard while it is open (the resume point, the tempo, the
    /// lines, the settings, the corrections laid over or not, a recording's sound, a place's doors, a view hidden), which
    /// goes with it. A drafts call is refused by the piece whose drafts they are (<see cref="DraftCall"/>).
    /// tests/shared/facade-calls-contract.test.mjs has every change the app makes in one of the two.
    /// </summary>
    private static readonly FrozenSet<string> s_changes = FrozenSet.Create(
        StringComparer.Ordinal,
        "phrases.edit", "labels.edit", "ownReading.edit", "idea.keep", "idea.rename", "idea.note", "idea.remove",
        "project.metadata", "pieces.save", "check.resolve", "check.mark", "check.unmark",
        "ink.add", "ink.remove", "ink.clear", "highlight.add", "highlight.remove", "note.add", "note.change", "note.remove",
        "fingering.set", "fingering.remove", "bookmark.add", "bookmark.change", "bookmark.move", "bookmark.remove", "bookmark.form",
        "category.add", "category.rename", "category.remove",
        "corrections.begin", "corrections.add", "corrections.set", "corrections.change", "corrections.remove", "corrections.revert",
        "corrections.undo", "corrections.variant", "corrections.drop", "corrections.save", "corrections.acceptDraft", "corrections.undoDraft",
        "performance.add", "performance.rename", "performance.dismiss", "performance.take", "performance.takeAll", "performance.restore",
        "recording.segment.add", "recording.segment.change", "recording.segment.remove",
        "sources.document", "sources.documentNotes", "sources.relink", "sources.makeWorking", "sources.notes.frame", "sources.notes.hear",
        "sources.notes.recognise", "sources.notes.remove", "sources.notes.restore", "sources.original.add", "sources.original.remove", "sources.original.restore", "sources.rename",
        "resume.rename", "resume.remove",
        "drafts.accept", "drafts.add", "drafts.addFromRecording", "drafts.anchor", "drafts.base", "drafts.beside", "drafts.bridge", "drafts.carry",
        "drafts.guitarString", "drafts.leave", "drafts.leaveBridge", "drafts.leaveSeam", "drafts.movePlace", "drafts.newGuitar",
        "drafts.newInKey", "drafts.place", "drafts.putIn", "drafts.remove", "drafts.removeTry", "drafts.rename", "drafts.resize", "drafts.take", "drafts.takeFrom", "drafts.takeOut",
        "drafts.takeSure", "drafts.tempo", "drafts.transpose", "drafts.try", "drafts.tryNote", "drafts.unanchor", "drafts.undo",
        "document.ink.add", "document.ink.remove", "document.ink.clear", "document.bookmark.add", "document.bookmark.rename",
        "document.bookmark.remove", "document.replace", "document.read", "document.vector");

    /// <summary>Refuses <paramref name="call"/> ("readOnly", in the musician's language) when it would change a piece a later build saved.</summary>
    public static void Refuse(string call, Project project, Func<Words> words)
    {
        if (project.IsReadOnly && s_changes.Contains(call))
        {
            ProjectFileException reason = ProjectFile.SavedByLaterBuild();
            throw new FacadeException("readOnly", words().T(reason.Message, reason.RussianMessage ?? reason.Message));
        }
    }
}