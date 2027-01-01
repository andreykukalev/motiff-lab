namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>Why a package does not open: each has its own words and its own way out on the screen (PKG-22, PKG-23).</summary>
internal enum PackageFailure
{
    /// <summary>Another kind of file, whatever it is called.</summary>
    NotAPackage,

    /// <summary>A package cut short or changed on its way: nothing of it is added, and the sender can send it again.</summary>
    Damaged,

    /// <summary>Made by a later version of the app (<see cref="PackageException.App"/>): it opens after an update.</summary>
    Newer,
}

/// <summary>A package that does not open. The message is for the developer; the app says it in its own words by <see cref="Failure"/>.</summary>
internal sealed class PackageException(PackageFailure failure, string message, Exception? inner = null) : Exception(message, inner)
{
    public PackageFailure Failure { get; } = failure;

    /// <summary>The version of the app that made a <see cref="PackageFailure.Newer"/> package, as it calls itself ("1.45"); null when the package does not say.</summary>
    public string? App { get; init; }

    internal static PackageException Damaged(string what, Exception? inner = null) => new(PackageFailure.Damaged, $"The package is damaged: its {what} cannot be read.", inner);
}