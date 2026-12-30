namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What of the copy that lost a merge the merged project does not hold (0026 C2): an entity or field both copies changed
/// since the base (or that differs, with no base), where the copy that won keeps its own.
/// </summary>
/// <param name="In">Where in the project file, as <see cref="ProjectSync.Fields"/> names it: "workspace.observations",
/// "notes.edits", "notes.scan.marks", "workspace.metadata", …</param>
/// <param name="Id">The entity there: its id, the note a correction is of, a mark's kind, bar and staff ("meter|3|"); null
/// for a whole field, and for every correction of the other copy when the two copies' notes differ (S9's source guard).</param>
internal sealed record MergeConflict(string In, string? Id);

/// <summary>Two copies of one project merged: the project and what of the copy that lost it does not hold.</summary>
internal sealed record MergedProject(Project Project, IReadOnlyList<MergeConflict> Conflicts);