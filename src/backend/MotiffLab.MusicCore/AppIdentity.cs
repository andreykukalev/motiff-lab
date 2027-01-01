namespace MotiffLab.MusicCore;

/// <summary>
/// The app's name, a working one: music-core says it from here alone, and its texts say <c>{app}</c> (0052). The iPad app has its
/// own place, <c>src/ipad/App/Config/Base.xcconfig</c>; a test keeps the two the same. What marks a file's format
/// («Motiff Lab scan: …») is no name and stays when the app is renamed.
/// </summary>
internal static class AppIdentity
{
    public const string Name = "Motiff Lab";
}