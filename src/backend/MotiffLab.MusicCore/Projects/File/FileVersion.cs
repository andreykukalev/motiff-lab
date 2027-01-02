namespace MotiffLab.MusicCore.Projects.File;

/// <summary>Which version a project's file has, by what the project holds (decision record 0051; docs/project-file.md, "Version 29").</summary>
internal static class FileVersion
{
    /// <summary>
    /// <see cref="ProjectFile.Newest"/> when the project holds what only that version has, another musician's marks or what the
    /// app named a draft by, else <see cref="ProjectFile.Version"/>, which the builds before go on changing.
    /// </summary>
    internal static int Of(Project project) =>
        project.Received.Count > 0 || project.Drafts.Any(static draft => draft.Given is not null) || project.Unknown.Any(static entity => entity.List == ReceivedCodec.ReceivedList)
            ? ProjectFile.Newest : ProjectFile.Version;

    /// <summary>The "version" and "minReader" to write: the project's own, or the larger ones of the later version it was read from.</summary>
    internal static (int Version, int MinReader) Written(Project project) => project.Newer is { } newer
        ? (Math.Max(newer.Version, Of(project)), Math.Max(newer.MinReader, ProjectFile.MinReader))
        : (Of(project), ProjectFile.MinReader);
}