namespace MotiffLab.MusicCore.Projects;

/// <summary>A project file or saved project that cannot be opened. The message is the reason in English, for a log.</summary>
public sealed class ProjectFileException(string message) : Exception(message)
{
    private readonly Func<Words, string>? _said;

    /// <summary>A file refused for a reason the player can act on, written in every language.</summary>
    public ProjectFileException(Func<Words, string> said)
        : this((said ?? throw new ArgumentNullException(nameof(said)))(Words.English)) => _said = said;

    /// <summary>A file of another kind, whatever it is named.</summary>
    internal static ProjectFileException NotAProject() => new(static w => w.Say("projects.projectFileException.thisIsNotAMotiff"));

    /// <summary>A variation made in a later version, by an operation this one does not know.</summary>
    internal static ProjectFileException UnknownOperation(string operation) => new(w => w.Say("projects.projectFileException.unknownOperation", ("operation", operation)));

    /// <summary>Whether the project was refused because it is read-only: read from a later version, never saved here (0026 S6).</summary>
    public bool ReadOnly { get; init; }

    /// <summary>The reason in the player's language; where only the field that cannot be read is known, English names it and the other languages say the file is damaged.</summary>
    public string Text(Words words) => _said?.Invoke(words) ?? words.Say("projects.projectFileException.damaged", ("reason", Message));
}