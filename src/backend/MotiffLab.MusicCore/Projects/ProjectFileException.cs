namespace MotiffLab.MusicCore.Projects;

/// <summary>A project file or saved project that cannot be opened. The message is a plain reason for the player.</summary>
public sealed class ProjectFileException(string message) : Exception(message)
{
    /// <summary>What a Russian reader is told of a file with no reason of its own in Russian: the field that cannot be read is named in the English one only.</summary>
    private const string RussianDamaged = "Этот файл Motiff Lab повреждён, и прочитать его не получилось.";

    /// <summary>The reason in Russian, where the reader gives one (a file of a newer version, #363).</summary>
    public string? RussianMessage { get; init; }

    /// <summary>Whether the project was refused because it is read-only: read from a later version, never saved here (0026 S6).</summary>
    public bool ReadOnly { get; init; }

    /// <summary>The reason in the language; in Russian the file is said to be damaged where there is no reason of its own.</summary>
    public string Text(Words words) => words.IsRussian ? RussianMessage ?? RussianDamaged : Message;
}