using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>The golden project files of the format tests (Golden/README.md), read from the build output and written again on purpose.</summary>
internal static class GoldenFiles
{
    /// <summary>A file's text with one kind of line ending, to compare.</summary>
    public static string Text(byte[] bytes) => Encoding.UTF8.GetString(bytes).ReplaceLineEndings("\n");

    /// <summary>What version 25 writes for a piece the musician has set no phrases in (decision record 0043).</summary>
    public const string NoPhrases = """{"ends":[],"cuts":[],"names":[],"partNames":[]}""";

    /// <summary>What versions 12 to 24 wrote for a piece whose found phrases the musician had not changed.</summary>
    public const string NoPhraseEdits = """{"added":[],"removed":[],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""";

    /// <summary>
    /// <paramref name="earlier"/>, a file of versions 16 to 24 whose phrases the musician had not changed, as this version
    /// writes it: its version, "minReader" and the phrases of version 25.
    /// </summary>
    public static JsonObject AsThisVersion(JsonObject earlier)
    {
        earlier["version"] = ProjectFile.Version;
        earlier["minReader"] = ProjectFile.MinReader;
        earlier["workspace"]!["phrases"] = JsonNode.Parse(NoPhrases);
        return earlier;
    }

    /// <summary><paramref name="today"/>, a file of this version with no phrases, as version <paramref name="version"/> (16 to 24) laid it out: that version and its phrases.</summary>
    public static JsonObject AsVersion(JsonObject today, int version)
    {
        today["version"] = version;
        today["workspace"]!["phrases"] = JsonNode.Parse(NoPhraseEdits);
        return today;
    }

    /// <summary>A golden file as the tests see it.</summary>
    public static byte[] Kept(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", name));

    /// <summary>
    /// That <paramref name="written"/> is the golden and that the golden reads back and is written unchanged; with
    /// MOTIFF_UPDATE_SNAPSHOTS=1 it writes the golden instead, when the format changes on purpose. With
    /// <paramref name="earlier"/>, the goldens earlier versions wrote of the same project, that each reads and is written
    /// as this golden: the conversion to today's version changes nothing of the project.
    /// </summary>
    public static void AssertIs(string name, byte[] written, IReadOnlyList<string>? earlier = null, [System.Runtime.CompilerServices.CallerFilePath] string source = "")
    {
        if (Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1")
        {
            File.WriteAllBytes(Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(source))!, "Golden", name), written);
            return;
        }

        byte[] kept = Kept(name);
        Assert.Equal(Text(kept), Text(written));
        Assert.Equal(Text(kept), Text(ProjectFile.Write(ProjectFile.Read(kept))));
        foreach (string before in earlier ?? [])
        {
            Assert.Equal(Text(kept), Text(ProjectFile.Write(ProjectFile.Read(Kept(before)))));
        }
    }
}