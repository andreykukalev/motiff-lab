using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>The golden project files of the format tests (Golden/README.md), read from the build output and written again on purpose.</summary>
internal static class GoldenFiles
{
    /// <summary>A file's text with one kind of line ending, to compare.</summary>
    public static string Text(byte[] bytes) => Encoding.UTF8.GetString(bytes).ReplaceLineEndings("\n");

    /// <summary>What this version writes for a piece the musician has set no phrases in (decision record 0043).</summary>
    public const string NoPhrases = """{"spans":[],"cuts":[],"names":[],"partNames":[]}""";

    /// <summary>What versions 12 to 24 wrote for a piece whose found phrases the musician had not changed.</summary>
    public const string NoPhraseEdits = """{"added":[],"removed":[],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""";

    /// <summary>
    /// <paramref name="earlier"/>, a file of versions 16 to 24 whose phrases the musician had not changed, as this version
    /// writes it: its version, "minReader", the phrases of version 25 with their spans of version 28 and the exact tempos (<see cref="WithExactTempos"/>).
    /// </summary>
    public static JsonObject AsThisVersion(JsonObject earlier)
    {
        earlier["version"] = ProjectFile.Version;
        earlier["minReader"] = ProjectFile.MinReader;
        earlier["workspace"]!["phrases"] = JsonNode.Parse(NoPhrases);
        return WithExactTempos(earlier);
    }

    /// <summary>A piece the build after this one saved: phrases with music between them in a file of the next version, which this build only reads.</summary>
    public static byte[] OfTheNextVersion()
    {
        JsonObject file = JsonNode.Parse(Kept(PhrasesApartFormatTests.Golden))!.AsObject();
        file["version"] = ProjectFile.Version + 1;
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    /// <summary>A file of versions 12 to 27 with the tempo of its resume points as version 28 keeps it: "tempoShare", the percent in hundredths, in the place of "tempoPercent".</summary>
    public static JsonObject WithExactTempos(JsonObject earlier)
    {
        foreach (JsonObject point in (((earlier["workspace"] ?? earlier)["resumePoints"] as JsonArray) ?? []).OfType<JsonObject>())
        {
            if (point.Remove("tempoPercent", out JsonNode? percent))
            {
                point["tempoShare"] = percent!.GetValue<int>() / 100m;
            }
        }

        return earlier;
    }

    /// <summary>A file of this version as versions 25 to 27 saved it: its phrases, one after another, by where they end, and the tempo as a whole percent.</summary>
    public static JsonObject AsSavedBefore28(JsonObject file, int version)
    {
        file["version"] = version;
        file["minReader"] = 25;
        JsonObject workspace = file["workspace"]!.AsObject();
        workspace["resumePoints"] = WithPercents(workspace["resumePoints"]!.DeepClone().AsArray());
        JsonObject phrases = workspace["phrases"]!.AsObject();
        phrases.Remove("spans", out JsonNode? spans);
        phrases.Insert(0, "ends", new JsonArray([.. spans!.AsArray().Select(static span => (JsonNode)(span!["onset"]!.GetValue<long>() + span["duration"]!.GetValue<long>()))]));
        return file;
    }

    /// <summary>The phrases of a file of versions 25 to 27 as this version writes them.</summary>
    public static JsonNode WithSpans(JsonNode phrases)
    {
        JsonObject today = phrases.DeepClone().AsObject();
        today.Remove("ends", out JsonNode? ends);
        long start = 0;
        var spans = new JsonArray();
        foreach (long end in ends!.AsArray().Select(static end => end!.GetValue<long>()))
        {
            spans.Add(new JsonObject { ["onset"] = start, ["duration"] = end - start });
            start = end;
        }

        today.Insert(0, "spans", spans);
        return today;
    }

    /// <summary>The other way: the resume points of a file of this version with the whole percent versions 12 to 27 kept.</summary>
    public static JsonArray WithPercents(JsonArray points)
    {
        foreach (JsonObject point in points.OfType<JsonObject>())
        {
            int index = point.IndexOf("tempoShare");
            decimal share = point["tempoShare"]!.GetValue<decimal>();
            point.RemoveAt(index);
            point.Insert(index, "tempoPercent", (int)(share * 100));
        }

        return points;
    }

    /// <summary><paramref name="today"/>, a file of this version with no phrases, as version <paramref name="version"/> (16 to 24) laid it out: that version and its phrases.</summary>
    public static JsonObject AsVersion(JsonObject today, int version)
    {
        today["version"] = version;
        today["workspace"]!["phrases"] = JsonNode.Parse(NoPhraseEdits);
        _ = today["workspace"]!["resumePoints"] is JsonArray points ? WithPercents(points) : null;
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