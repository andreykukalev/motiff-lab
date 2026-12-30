using System.Runtime.InteropServices;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What the core says of itself, the "version" call: the numbers an app asks before it trusts what it kept.</summary>
internal static class VersionAnswer
{
    /// <summary>The runtime the facade runs on, for logs.</summary>
    private static string Runtime =>
        $"{RuntimeInformation.FrameworkDescription}; {RuntimeInformation.RuntimeIdentifier}; " +
        (OperatingSystem.IsBrowser() ? "WebAssembly" : System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported ? "JIT" : "NativeAOT");

    /// <summary>{"contract", "projectFile", "runtime", "reader"}; "reader" is the PDF reader's, by which its checks are kept (#1428).</summary>
    internal static string Write() => Answer.Write(json =>
    {
        json.WriteNumber("contract", MusicCoreFacade.Contract);
        json.WriteNumber("projectFile", ProjectFile.Version);
        json.WriteString("runtime", Runtime);
        json.WriteString("reader", VectorRequest.Reader);
    });
}