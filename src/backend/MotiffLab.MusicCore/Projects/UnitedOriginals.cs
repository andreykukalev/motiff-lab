namespace MotiffLab.MusicCore.Projects;

/// <summary>A copy's work on its originals once the originals of two copies are one list (<see cref="PieceOriginals.Merge"/>): kept by the ids that list has.</summary>
internal static class UnitedOriginals
{
    /// <summary>The project with <paramref name="originals"/> for its own, and what was made on its files under their ids.</summary>
    public static Project Onto(this Project project, IReadOnlyList<PieceOriginal> originals) => project.ReceivedOnto(originals) with
    {
        KeptOriginals = originals,
        Sources = project.Sources with { Recordings = project.RecordingsOnto(originals), Marks = Onto(project.Sources.Marks, project, originals) },
    };

    /// <summary>What the musician made on the piece's recordings, under the ids of <paramref name="originals"/>.</summary>
    public static Dictionary<string, RecordingWork> RecordingsOnto(this Project project, IReadOnlyList<PieceOriginal> originals) =>
        Onto(project.Sources.Recordings, project, originals);

    /// <summary>The project with the pages of each other musician's layer under the ids of <paramref name="originals"/>.</summary>
    public static Project ReceivedOnto(this Project project, IReadOnlyList<PieceOriginal> originals) => project.Received.Count == 0 ? project
        : project with { Received = [.. project.Received.Select(layer => layer with { Pages = Onto(layer.Pages, project, originals) })] };

    /// <summary>
    /// What <paramref name="project"/> keeps by its originals' ids, each under the id <paramref name="originals"/> know the same
    /// file by (its fingerprint, else its id): a file added on two devices has an id of its own on each, and one copy's
    /// originals are laid over the other's when they meet (<see cref="PieceOriginals.Merge"/>).
    /// </summary>
    private static Dictionary<string, T> Onto<T>(IReadOnlyDictionary<string, T> kept, Project project, IReadOnlyList<PieceOriginal> originals)
    {
        Dictionary<string, T> onto = new(StringComparer.Ordinal);
        foreach ((string id, T value) in kept)
        {
            // A piece may hold the same file twice: an id the list has for this file stays.
            PieceOriginal[] same = project.FindOriginal(id)?.Sha256 is { } sha ? [.. originals.Where(original => original.Matches(sha))] : [];
            onto[(same.FirstOrDefault(original => original.Id == id) ?? same.FirstOrDefault())?.Id ?? id] = value;
        }

        return onto;
    }
}