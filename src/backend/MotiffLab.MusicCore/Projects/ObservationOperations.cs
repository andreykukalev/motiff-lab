namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The operations on what the player kept about the piece's phrases (#78), the ideas (<see cref="Project.Observations"/>). Each
/// is pure: the same piece and arguments give the same piece.
/// </summary>
internal static class ObservationOperations
{
    /// <summary>The project with the observation kept after the others.</summary>
    /// <exception cref="ArgumentException">An observation with the same id is already kept.</exception>
    public static Project Keep(this Project project, Observation observation)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(observation);
        return project.Observations.Any(kept => kept.Id == observation.Id)
            ? throw new ArgumentException($"The project already keeps an observation {observation.Id}.", nameof(observation))
            : project with { Observations = [.. project.Observations, observation] };
    }

    /// <summary>The project with one observation renamed; the others stay as they are.</summary>
    /// <exception cref="ArgumentException">The name is blank.</exception>
    /// <exception cref="KeyNotFoundException">No observation has the id.</exception>
    public static Project RenameObservation(this Project project, string id, string name)
    {
        ArgumentNullException.ThrowIfNull(project);
        Observation renamed = Kept(project, id).Rename(name);
        return project with { Observations = [.. project.Observations.Select(kept => kept.Id == id ? renamed : kept)] };
    }

    /// <summary>The project without the observation; the others keep their order.</summary>
    /// <exception cref="KeyNotFoundException">No observation has the id.</exception>
    public static Project DeleteObservation(this Project project, string id)
    {
        ArgumentNullException.ThrowIfNull(project);
        _ = Kept(project, id);
        return project with { Observations = [.. project.Observations.Where(kept => kept.Id != id)] };
    }

    /// <summary>The project with the observation's note changed to <paramref name="note"/>; blank takes the note away.</summary>
    /// <exception cref="KeyNotFoundException">No observation has the id.</exception>
    /// <exception cref="ArgumentException">The note is blank and the observation keeps no variation.</exception>
    public static Project ChangeObservationNote(this Project project, string id, string? note)
    {
        ArgumentNullException.ThrowIfNull(project);
        Observation changed = Kept(project, id).WithNote(note);
        return project with { Observations = [.. project.Observations.Select(kept => kept.Id == id ? changed : kept)] };
    }

    private static Observation Kept(Project project, string id) =>
        project.Observations.FirstOrDefault(observation => observation.Id == id) ?? throw new KeyNotFoundException($"The project keeps no observation {id}.");
}