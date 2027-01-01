using System.Reflection;

using MotiffLab.MusicCore;

namespace MotiffLab.Api.Assistant;

/// <summary>The assistant's instructions, one versioned file in Assistant/Prompts built into the API (0003 section 8), the same wherever a question is asked.</summary>
internal static class AssistantPrompts
{
    /// <summary>The version of the instructions, the name of their file, logged with each turn.</summary>
    public const string Version = "assistant-v4";

    private static readonly Lazy<string> s_text = new(Load);

    /// <summary>The instructions for a musician whose app is in <paramref name="language"/>.</summary>
    public static string For(string language) =>
        s_text.Value.Replace("{language}", Languages.Of(language).ToString(), StringComparison.Ordinal);

    private static string Load()
    {
        Assembly assembly = typeof(AssistantPrompts).Assembly;
        string resource = assembly.GetManifestResourceNames().Single(static found => found.EndsWith($"{Version}.md", StringComparison.Ordinal));
        using Stream stream = assembly.GetManifestResourceStream(resource)!;
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd();
    }
}