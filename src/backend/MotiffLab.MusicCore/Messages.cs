using System.Collections.Concurrent;
using System.Collections.Frozen;
using System.Text;
using System.Text.Json;

namespace MotiffLab.MusicCore;

/// <summary>
/// The sentences of the core by key and language (0052), from the files <c>Text/&lt;Area&gt;.&lt;language&gt;.json</c> in the
/// assembly: one file an area and language, its keys starting with the area's name («analysis.barText.pickup»). A file is
/// read, and a text parsed, when it is first asked for. <c>{app}</c> in any text is the app's name (<see cref="AppIdentity"/>).
/// </summary>
internal static class Messages
{
    private static readonly ConcurrentDictionary<(string Area, TextLanguage Language), FrozenDictionary<string, string>> s_files = [];
    private static readonly ConcurrentDictionary<(string Key, TextLanguage Language), Message> s_messages = [];

    /// <summary>The sentence under <paramref name="key"/> in the language, with its values.</summary>
    public static string Say(string key, TextLanguage language, ReadOnlySpan<(string Name, MessageValue Value)> values)
    {
        var text = new StringBuilder();
        s_messages.GetOrAdd((key, language), static asked => Message.Parse(TextOf(asked.Key, asked.Language))).Write(text, values, language);
        return text.ToString();
    }

    /// <summary>The texts of an area in a language, by key.</summary>
    public static IReadOnlyDictionary<string, string> Of(string area, TextLanguage language) => s_files.GetOrAdd((area, language), static asked => Read(asked.Area, asked.Language));

    /// <summary>The areas that have files.</summary>
    public static IEnumerable<string> Areas => typeof(Messages).Assembly.GetManifestResourceNames()
        .Where(static name => name.EndsWith(FileName("", TextLanguage.English), StringComparison.Ordinal)).Select(static name => name[..name.IndexOf('.', StringComparison.Ordinal)]);

    private static string TextOf(string key, TextLanguage language) =>
        Of(key[..key.IndexOf('.', StringComparison.Ordinal)], language).GetValueOrDefault(key) ?? throw new KeyNotFoundException($"There is no text {key} in {language}.");

    private static FrozenDictionary<string, string> Read(string area, TextLanguage language)
    {
        string name = FileName(area, language);
        using Stream stream = typeof(Messages).Assembly.GetManifestResourceStream(name) ?? throw new KeyNotFoundException($"There is no file of texts {name}.");
        using JsonDocument file = JsonDocument.Parse(stream);
        return file.RootElement.EnumerateObject().ToFrozenDictionary(static text => text.Name, static text => text.Value.GetString()!.Replace("{app}", AppIdentity.Name, StringComparison.Ordinal), StringComparer.Ordinal);
    }

    private static string FileName(string area, TextLanguage language) => $"{area}.{(language == TextLanguage.Russian ? "ru" : "en")}.json";
}