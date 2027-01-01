namespace MotiffLab.MusicCore.Projects.Stacks;

/// <summary>
/// What the envelope of a stack file says (docs/stack-file.md), read without its pieces, as
/// <see cref="Playlists.PlaylistsEnvelope"/> is for the playlists: the API checks a file by it, so it keeps a file of any
/// version, a later one too, exactly as sent.
/// </summary>
/// <param name="Version">The file's version, 1 or more; it may be later than this build's.</param>
/// <param name="MinReader">The oldest version that may read it, 1 or more.</param>
public sealed record StackEnvelope(int Version, int MinReader)
{
    /// <exception cref="ProjectFileException">Not a stack file, or its "version" or "minReader" is not a whole number of 1 or more.</exception>
    public static StackEnvelope Read(ReadOnlySpan<byte> data) => StackFile.ReadEnvelope(data);
}