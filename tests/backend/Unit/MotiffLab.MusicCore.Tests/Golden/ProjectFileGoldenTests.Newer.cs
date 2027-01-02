using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Golden;

/// <summary>What today's reader does with a file of a later version (#314, #315): it opens read-only, or is refused.</summary>
public partial class ProjectFileGoldenTests
{
    /// <summary>The future file made while version 18 was today's: the version 18 file with version 19 and a "minReader" of 18 (#314, #315).</summary>
    private const string Future18 = "v19-future.motiff.json";

    /// <summary>The future file made while version 19 was today's: the version 19 file with version 20, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future19 = "v20-future.motiff.json";

    /// <summary>The future file made while version 20 was today's: the version 20 file with version 21, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future20 = "v21-future.motiff.json";

    /// <summary>The future file made while version 21 was today's: the version 21 file with version 22, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future21 = "v22-future.motiff.json";

    /// <summary>The future file made while version 22 was today's: the version 22 file with version 23, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future22 = "v23-future.motiff.json";

    /// <summary>The future file made while version 23 was today's: the version 23 file with version 24, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future23 = "v24-future.motiff.json";

    /// <summary>The future file made while version 24 was today's: the version 24 file with version 25, a "minReader" of 18 and the changes of <see cref="Future18"/>.</summary>
    private const string Future24 = "v25-future.motiff.json";

    /// <summary>The future file made while version 25 was today's: the version 25 file with version 26, a "minReader" of 25 and the changes of <see cref="Future18"/>.</summary>
    private const string Future25 = "v26-future.motiff.json";

    /// <summary>The future file made while version 26 was today's: the version 26 file with version 27, a "minReader" of 25 and the changes of <see cref="Future18"/>.</summary>
    private const string Future26 = "v27-future.motiff.json";

    /// <summary>The future file made while version 27 was today's: the version 27 file with version 28, a "minReader" of 25 and the changes of <see cref="Future18"/>.</summary>
    private const string Future27 = "v28-future.motiff.json";

    /// <summary>The future file made while version 28 was the newest: the version 28 file with version 29, a "minReader" of 28 and the changes of <see cref="Future18"/>.</summary>
    private const string Future28 = "v29-future.motiff.json";

    /// <summary>The future file of today: the version 28 file, which a piece with nothing of version 29 stays, with version 30 and a "minReader" of 28, the changes of <see cref="Future18"/>.</summary>
    private const string Future = "v30-future.motiff.json";

    /// <summary>
    /// The future file made while version 18 was today's (#314, #315): the version 18 file with version 19 and "minReader"
    /// 18, an unknown field at the top level, in the workspace and in an entity of each workspace list a note piece keeps,
    /// an unknown per-piece setting and a variation with a step of an unknown operation.
    /// </summary>
    [Fact]
    public void The_future_file_of_version_18_is_the_version_18_file_with_version_19_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked18)), 19), Node(File(Future18))), "the future file of version 18 is the version 18 file with exactly these changes");

    /// <summary>The future file made while version 19 was today's: the version 19 file with version 20, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_19_is_the_version_19_file_with_version_20_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked19)), 20), Node(File(Future19))), "the future file of version 19 is the version 19 file with exactly these changes");

    /// <summary>The future file made while version 20 was today's: the version 20 file with version 21, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_20_is_the_version_20_file_with_version_21_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked20)), 21), Node(File(Future20))), "the future file of version 20 is the version 20 file with exactly these changes");

    /// <summary>The future file made while version 21 was today's: the version 21 file with version 22, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_21_is_the_version_21_file_with_version_22_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked21)), 22), Node(File(Future21))), "the future file of version 21 is the version 21 file with exactly these changes");

    /// <summary>The future file made while version 22 was today's: the version 22 file with version 23, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_22_is_the_version_22_file_with_version_23_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked22)), 23), Node(File(Future22))), "the future file of version 22 is the version 22 file with exactly these changes");

    /// <summary>The future file made while version 23 was today's: the version 23 file with version 24, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_23_is_the_version_23_file_with_version_24_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked23)), 24), Node(File(Future23))), "the future file of version 23 is the version 23 file with exactly these changes");

    /// <summary>The future file made while version 24 was today's: the version 24 file with version 25, "minReader" 18 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_24_is_the_version_24_file_with_version_25_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked24)), 25), Node(File(Future24))), "the future file of version 24 is the version 24 file with exactly these changes");

    /// <summary>
    /// The future file of version 24 guessed a version 25 that kept the phrases of version 24; version 25 replaced them
    /// with the musician's own (decision record 0043), so the file has version 25 in a shape no build wrote and is damaged.
    /// </summary>
    [Fact]
    public void The_future_file_of_version_24_has_version_25_with_the_phrases_of_version_24_and_is_damaged()
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(File(Future24)));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    /// <summary>The future file made while version 25 was today's: the version 25 file with version 26, "minReader" 25 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_25_is_the_version_25_file_with_version_26_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked25)), 26), Node(File(Future25))), "the future file of version 25 is the version 25 file with exactly these changes");

    /// <summary>The future file made while version 26 was today's: the version 26 file with version 27, "minReader" 25 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_26_is_the_version_26_file_with_version_27_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked26)), 27), Node(File(Future26))), "the future file of version 26 is the version 26 file with exactly these changes");

    /// <summary>The future file made while version 27 was today's: the version 27 file with version 28, "minReader" 25 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_27_is_the_version_27_file_with_version_28_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked27)), 28), Node(File(Future27))), "the future file of version 27 is the version 27 file with exactly these changes");

    /// <summary>
    /// The future file of version 27 guessed a version 28 that kept the phrases of version 27 in a row; in version 28 each says
    /// where it starts and ends (decision record 0048), so the file has version 28 in a shape no build wrote and is damaged.
    /// </summary>
    [Fact]
    public void The_future_file_of_version_27_has_version_28_with_the_phrases_of_version_27_and_is_damaged()
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(File(Future27)));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    /// <summary>The future file made while version 28 was the newest: the version 28 file with version 29, "minReader" 28 and the same changes.</summary>
    [Fact]
    public void The_future_file_of_version_28_is_the_version_28_file_with_version_29_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked)), 29), Node(File(Future28))), "the future file of version 28 is the version 28 file with exactly these changes");

    /// <summary>Today's future file: the version 28 file with version 30, "minReader" 28 and the same changes.</summary>
    [Fact]
    public void The_future_file_is_the_version_28_file_with_version_30_unknown_fields_an_unknown_setting_and_an_unknown_operation() =>
        Assert.True(JsonNode.DeepEquals(Futured(Node(File(Worked)), 30), Node(File(Future))), "the future file is the version 28 file with exactly these changes");

    /// <summary>The changes <see cref="Future18"/>, <see cref="Future19"/>, <see cref="Future20"/>, <see cref="Future21"/>, <see cref="Future22"/>, <see cref="Future23"/>, <see cref="Future24"/>, <see cref="Future25"/>, <see cref="Future26"/>, <see cref="Future27"/> and <see cref="Future"/> make to the file of the version before theirs.</summary>
    internal static JsonObject Futured(JsonObject file, int version)
    {
        file["version"] = version;
        // A file later than version 25 keeps the phrases of version 25, which no reader before it reads (decision record 0043), one later than 28 those of 28 (0048).
        file["minReader"] = version > 28 ? 28 : version > 25 ? 25 : 18;
        file["future"] = new JsonObject { ["note"] = "A field a later version adds." };
        JsonObject work = file["workspace"]!.AsObject();
        work["future"] = 1;
        foreach (string list in (string[])["motifs", "variations", "observations", "resumePoints"])
        {
            work[list]![0]!["future"] = $"A field a later version adds to {list}.";
        }

        work["bookmarks"]!["categories"]![0]!["future"] = 2;
        work["settings"]!["future.setting"] = "on";
        work["variations"]![1]!["steps"]![0]!["operation"] = "V99";
        return file;
    }

    /// <summary>
    /// Read-only opening (S6, #315), flipping council fact V3: a file of a later version whose "minReader" is this build's
    /// opens, every unknown field, setting and operation kept, and is written again as it was, its version and "minReader"
    /// the larger of its own and this build's; it is never saved (<see cref="ProjectFile.Save"/>).
    /// </summary>
    [Fact]
    public void The_future_file_opens_read_only_and_is_written_back_whole_but_never_saved()
    {
        Project project = ProjectFile.Read(File(Future));
        OpenedProject opened = OpenedProject.Open(project);

        Assert.True(project.IsReadOnly);
        Assert.Equal(new NewerFile(30, ProjectFile.MinReader), project.Newer);
        Assert.True(JsonNode.DeepEquals(Node(File(Future)), Node(ProjectFile.Write(project))), "the future file is written back whole");
        Assert.True(ProjectFile.Read(ProjectFile.Write(project)).IsReadOnly);
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Save(project));
        Assert.True(refused.ReadOnly);
        Assert.StartsWith("Этот проект сохранён более новой версией Motiff Lab", refused.Text(Words.Russian), StringComparison.Ordinal);
        // The variation of the unknown operation is kept whole with its motif, made by a later build; the others open.
        UnknownEntity newer = Assert.Single(project.Unknown, entity => entity.Enum == UnknownEntity.NewerOperation);
        Assert.Equal(("variations", 1), (newer.List, newer.Index));
        Assert.Equal(2, opened.Motifs.Count);
        Assert.False(project.SettingOverrides.ContainsKey("future.setting"));
    }

    /// <summary>A file whose "minReader" is above this build, or of a later version without one, is refused before any other field is read (#315 criterion 4).</summary>
    [Theory]
    [InlineData(30, 30)]
    [InlineData(30, null)]
    [InlineData(28, 30)]
    public void A_file_this_build_may_not_read_is_refused_as_saved_by_a_newer_version(int version, int? minReader)
    {
        JsonObject file = Node(File(Future));
        file["version"] = version;
        file["minReader"] = minReader;
        if (minReader is null)
        {
            file.Remove("minReader");
        }

        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(Bytes(file)));

        Assert.Equal("This project was saved by a newer version of Motiff Lab. Update the app and try again.", refused.Message);
    }

    /// <summary>
    /// The future files made while version 18 to 23, 25, 26 and 28 were today's now have an earlier version or this one (#314, #315): each
    /// opens to be worked on, not read-only, its unknown fields, setting and operation kept, and is saved whole as this
    /// version.
    /// </summary>
    [Theory]
    [InlineData(Future18)]
    [InlineData(Future19)]
    [InlineData(Future20)]
    [InlineData(Future21)]
    [InlineData(Future22)]
    [InlineData(Future23)]
    [InlineData(Future25)]
    [InlineData(Future26)]
    [InlineData(Future28)]
    public void The_future_files_of_versions_18_to_23_25_26_and_28_now_open_to_be_saved_with_what_they_do_not_know_kept(string golden)
    {
        Project project = ProjectFile.Read(File(golden));

        Assert.False(project.IsReadOnly);
        Assert.True(JsonNode.DeepEquals(AsThisVersion(Node(File(golden))), Node(ProjectFile.Save(project))), "the file is saved whole");
        Assert.Single(project.Unknown, entity => entity.Enum == UnknownEntity.NewerOperation);
    }

    /// <summary>
    /// The future file with the version this build reads (criterion 3 of #313, as option A amends it), and the three values
    /// on the notes that sound put back: every other unknown value opens and is written back, and so are the unknown fields
    /// at the top level and in the workspace (S6, version 16 on).
    /// </summary>
    [Fact]
    public void The_future_file_of_version_17_opens_with_this_version_and_is_written_back_whole()
    {
        JsonObject file = Node(File(Future17));
        JsonObject worked = Node(File(Worked17));
        file = AsThisVersion(file);
        foreach (object[] row in RefusedValues)
        {
            if (Parent(worked, (string)row[1], out string known)[known] is JsonNode value)
            {
                Parent(file, (string)row[1], out string last)[last] = value.DeepClone();
            }
        }

        Project project = ProjectFile.Read(Bytes(file));
        OpenedProject opened = OpenedProject.Open(project);
        JsonObject written = Node(ProjectFile.Write(project));

        // All three motifs hold or own an unknown value, so they and their eleven variations are kept unknown.
        Assert.Empty(opened.Motifs);
        Assert.Empty(opened.Variations);
        Assert.Equal(
            KeptValues.Select(row => EntityOf((string)row[1])).Distinct().Order(),
            AllUnknown(project).Where(entity => entity.Enum is not null).Select(entity => (entity.List, entity.Index)).Order());
        Assert.Contains(opened.Notes, note => note.Id == "n_added_0001");
        Assert.Single(project.Performances);
        // The unknown fields stay: the top level's and the workspace's kept as fields, the motif's with the motif kept whole.
        Assert.True(JsonNode.DeepEquals(file, written), "the file is written back whole");
    }

    /// <summary>The future file made while version 17 was today's has version 18 without "minReader", which every file of version 18 or later has: it is damaged.</summary>
    [Fact]
    public void The_future_file_of_version_17_has_version_18_without_min_reader_and_is_damaged()
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(File(Future17)));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }
}