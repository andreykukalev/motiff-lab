using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.ProjectMergeTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// What an iPad keeps of project.resolve's answer once it acted on it (the second review of c-17a): a "file" it does not
/// upload is never sent (the iPad before c-17b records its hash, and no build sends a later build's file), so the next
/// download (project.pulled) writes over it, and whatever only this iPad had must be in "copy", a piece of its own that the
/// next pass sends as a new one, or the iPad is told that its copy "waits" and keeps it for the update.
/// </summary>
public class SyncAnswerTests
{
    private readonly MusicCoreFacade _facade = new();

    private static string Text(Project project) => Encoding.UTF8.GetString(ProjectFile.Write(project));

    private static Project Read(JsonElement answer, string field) => ProjectFile.Read(Encoding.UTF8.GetBytes(answer.GetProperty(field).GetString()!));

    private JsonElement Call(string name, object request)
    {
        JsonElement answer = JsonDocument.Parse(_facade.Call(0, name, JsonSerializer.Serialize(request))).RootElement;
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{name}: {error}");
        return answer;
    }

    private JsonElement Resolved(Project here, string savedHere, string online, Project? @base, bool? sendsFile = null) => Call("project.resolve", new
    {
        here = Text(here),
        savedHere,
        online,
        savedOnline = "2026-11-27T10:00:00Z",
        copyTitle = CopyTitle,
        @base = @base is null ? null : Text(@base),
        sendsFile,
    });

    /// <summary>
    /// The ideas on this iPad after it acted on an answer that sends nothing, as CloudSync.resolve does (it writes "file" in
    /// place and "copy" as a new piece), and then downloaded <paramref name="laterOnline"/>: the piece's and the copy's.
    /// </summary>
    private IReadOnlyList<string> AfterTheNextDownload(JsonElement resolved, string laterOnline)
    {
        Assert.False(resolved.GetProperty("upload").GetBoolean());
        Project piece = Read(Call("project.pulled", new { file = laterOnline, here = resolved.GetProperty("file").GetString() }), "file");
        IEnumerable<string> beside = resolved.GetProperty("copy").ValueKind == JsonValueKind.Null ? [] : Ideas(Read(resolved, "copy"));
        return [.. Ideas(piece).Concat(beside).Distinct(StringComparer.Ordinal).Order(StringComparer.Ordinal)];
    }

    /// <summary>A copy a later build saved online (the v20 golden) and this build's copy of it with an idea added here.</summary>
    internal static (string Online, Project Here) LaterBuildOnline()
    {
        string future = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Golden", "v30-future.motiff.json"));
        JsonObject today = JsonNode.Parse(future)!.AsObject();
        today["version"] = ProjectFile.Version;
        today.Remove("future");
        today["workspace"]!.AsObject().Remove("future");
        return (future, WithIdeas(ProjectFile.Read(Encoding.UTF8.GetBytes(today.ToJsonString())), Idea("o_here", "Here.")));
    }

    [Fact]
    public void An_app_that_sends_its_own_copy_keeps_it_beside_when_the_online_one_was_saved_last()
    {
        // Finding 1: without "sendsFile" and with the online copy saved last, "file" held both ideas and "copy" was null; the
        // iPad wrote "file", recorded its hash and never sent it, and the next download dropped the idea made here.
        Project @base = Piece();
        Project here = WithIdeas(@base, Idea("o_here", "Here."));
        Project online = WithIdeas(@base, Idea("o_online", "Online."));

        JsonElement resolved = Resolved(here, "2026-11-27T09:00:00Z", Text(online), @base);
        Assert.Equal(["o_here:Here."], Ideas(Read(resolved, "copy")));
        Assert.Equal(["o_here:Here.", "o_later:Later.", "o_online:Online."], AfterTheNextDownload(resolved, Text(WithIdeas(online, Idea("o_later", "Later.")))));
    }

    [Fact]
    public void A_merge_that_fails_its_self_check_keeps_this_ipads_copy_beside_for_an_app_that_sends_its_own()
    {
        // Notes renamed online and removed here cannot be merged; this iPad's copy was saved last and has an idea of its own.
        // Kept here with the online copy beside, it was never sent by the iPad before c-17b, and the next download lost the idea.
        Project @base = WithOtherNotes(Piece());
        Project here = WithIdeas(@base.DeleteNotes("n_2"), Idea("o_here", "Here."));
        Project online = Renamed(@base, "Urtext");

        JsonElement shipped = Resolved(here, "2026-11-27T11:00:00Z", Text(online), @base);
        Assert.False(shipped.GetProperty("merged").GetBoolean());
        Assert.Equal(["o_here:Here."], Ideas(Read(shipped, "copy")));
        Assert.Contains("o_here:Here.", AfterTheNextDownload(shipped, Text(WithIdeas(online, Idea("o_later", "Later.")))));

        // An app that sends "file" sends it on the next pass, so the copy beside is the online one, as before.
        JsonElement sends = Resolved(here, "2026-11-27T11:00:00Z", Text(online), @base, sendsFile: true);
        Assert.Equal("Urtext", NameOfOther(Read(sends, "copy")));
    }

    [Theory]
    [InlineData(null)]
    [InlineData(true)]
    public void A_later_builds_copy_online_is_kept_as_fetched_and_this_ipads_waits_for_the_update(bool? sendsFile)
    {
        // Finding 2: merged into a later build's copy, this iPad's idea was in a read-only "file" no build sends, and the next
        // download wrote over it. Kept beside as a piece of its own, the library held the piece twice (test 34 of 2026-12-29).
        (string future, Project here) = LaterBuildOnline();
        JsonElement resolved = Resolved(here, "2026-11-27T11:00:00Z", future, @base: null, sendsFile);
        Assert.True(resolved.GetProperty("readOnly").GetBoolean());
        Assert.True(resolved.GetProperty("waits").GetBoolean());
        Assert.Equal(JsonValueKind.Null, resolved.GetProperty("copy").ValueKind);
        Assert.False(resolved.GetProperty("upload").GetBoolean());
        Assert.False(resolved.GetProperty("merged").GetBoolean());
        Assert.Equal("[]", resolved.GetProperty("conflicts").GetRawText());
        Project kept = Read(resolved, "file");
        Assert.True(kept.IsReadOnly);
        Assert.Equal(here.Id, kept.Id);
        Assert.DoesNotContain(kept.Observations, idea => idea.Id == "o_here");
        Assert.Equal(1, JsonNode.Parse(resolved.GetProperty("file").GetString()!)!["workspace"]!["future"]!.GetValue<int>());
    }

    [Fact]
    public void A_copy_here_with_nothing_of_its_own_does_not_wait_for_the_update()
    {
        Project here = ProjectFile.Read(GoldenFiles.Kept("v28-drafts.motiff.json"));
        string online = Encoding.UTF8.GetString(GoldenFiles.OfTheNextVersion());

        JsonElement resolved = Resolved(here, "2026-12-30T11:00:00Z", online, @base: null, sendsFile: true);

        Assert.True(resolved.GetProperty("readOnly").GetBoolean());
        Assert.False(resolved.GetProperty("waits").GetBoolean());
        Assert.Equal(JsonValueKind.Null, resolved.GetProperty("copy").ValueKind);
    }

    /// <summary>What was only taken away here since both agreed is a change too: written over at once, it would come back.</summary>
    [Fact]
    public void A_copy_here_that_only_removed_something_waits_for_the_update()
    {
        Project @base = ProjectFile.Read(GoldenFiles.Kept("v28-drafts.motiff.json"));
        Project here = @base with { Drafts = [@base.Drafts[0]] };
        Assert.Equal(2, @base.Drafts.Count);
        string online = Encoding.UTF8.GetString(GoldenFiles.OfTheNextVersion());

        Assert.True(Resolved(here, "2026-12-30T11:00:00Z", online, @base, sendsFile: true).GetProperty("waits").GetBoolean());
        Assert.False(Resolved(@base, "2026-12-30T11:00:00Z", online, @base, sendsFile: true).GetProperty("waits").GetBoolean());
        // After the update the two merge: the draft stays removed, and the other's phrase is there.
        Project updated = @base with { Phrases = @base.Phrases.StartAt(new Tick(5760)) };
        Project merged = Read(Resolved(here, "2026-12-30T11:00:00Z", Text(updated), @base, sendsFile: true), "file");
        Assert.Equal([@base.Drafts[0].Id], merged.Drafts.Select(static draft => draft.Id));
        Assert.Equal([5760L], merged.Phrases.Ends.Select(static end => end.Value));
    }

    /// <summary>
    /// A later build's copy on both sides is one piece: the online one is kept, with none beside. The one here is as it came
    /// when it is what both last agreed on; else (put in the folder by hand) it waits, so nothing of it is lost.
    /// </summary>
    [Fact]
    public void Two_copies_of_a_later_build_never_make_a_second_piece()
    {
        Project here = Later(WithIdeas(Piece(), Idea("o_here", "Here.")));
        Project online = Later(WithIdeas(Piece(), Idea("o_online", "Online.")));

        foreach ((Project? @base, bool waits) in new[] { (here, false), (Piece(), true), ((Project?)null, true) })
        {
            JsonElement resolved = Resolved(here, "2026-11-27T11:00:00Z", Text(online), @base, sendsFile: true);

            Assert.Equal(["o_online:Online."], Ideas(Read(resolved, "file")));
            Assert.Equal(JsonValueKind.Null, resolved.GetProperty("copy").ValueKind);
            Assert.Equal(waits, resolved.GetProperty("waits").GetBoolean());
        }
    }

    /// <summary>What this iPad's copy says of the same phrases or the same place is seen though the later file says it in another shape.</summary>
    [Fact]
    public void A_copy_here_that_differs_only_where_the_later_file_has_another_shape_waits_too()
    {
        Project later = ProjectFile.Read(GoldenFiles.Kept(PhrasesApartFormatTests.Golden)) with { Newer = new NewerFile(ProjectFile.Newest + 1, ProjectFile.Newest + 1) };
        Project same = later with { Newer = null, UnknownFields = new Dictionary<string, IReadOnlyList<UnknownField>>() };
        Assert.True(SamePiece.AddsNothingTo(same, later, joining: false));

        // The ends alone are the same; the second phrase here starts where the first ends.
        Assert.False(SamePiece.AddsNothingTo(same with { Phrases = OwnPhrases.Of(OwnPhrases.InRow(later.Phrases.Spans.Select(static span => span.End)), later.Phrases.Cuts, later.Phrases.Names, later.Phrases.PartNames, later.Phrases.Remembered, later.Phrases.ToEnd) }, later, joining: false));
        Project faster = ProjectFile.Read(Encoding.UTF8.GetBytes(Text(same).Replace("\"tempoShare\": 0.625", "\"tempoShare\": 0.8", StringComparison.Ordinal)));
        Assert.Equal(0.8m, Assert.Single(faster.ResumePoints).TempoShare);
        Assert.False(SamePiece.AddsNothingTo(same with { ResumePoints = faster.ResumePoints }, later, joining: false));
    }

    /// <summary>
    /// Test 34 of the assignment of 2026-12-29 on two files: this iPad, still 1.31, marked a phrase offline; the other, on
    /// 1.32, marked another with music between. The other's copy comes whole and read-only, this one's waits; once this iPad
    /// is updated (its reader then gives the online file as one of its own version) the two merge into one piece with both.
    /// </summary>
    [Fact]
    public void Two_phrases_set_in_two_versions_are_both_in_the_one_piece_after_the_update()
    {
        Project @base = ProjectFile.Read(GoldenFiles.Kept("v28-drafts.motiff.json"));
        Project here = @base with { Phrases = @base.Phrases.StartAt(new Tick(1920)) };
        string online = Encoding.UTF8.GetString(GoldenFiles.OfTheNextVersion());

        JsonElement before = Resolved(here, "2026-12-30T11:00:00Z", online, @base, sendsFile: true);

        Assert.True(before.GetProperty("waits").GetBoolean());
        Assert.Equal(JsonValueKind.Null, before.GetProperty("copy").ValueKind);
        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(online), JsonNode.Parse(before.GetProperty("file").GetString()!)), before.GetProperty("file").GetString());

        Project updated = @base with { Phrases = @base.Phrases.Made(new TickSpan(new Tick(3840), 1920), "Ответ") };
        JsonElement after = Resolved(here, "2026-12-30T11:00:00Z", Text(updated), @base, sendsFile: true);

        Assert.False(after.GetProperty("waits").GetBoolean());
        Assert.True(after.GetProperty("upload").GetBoolean());
        Assert.Equal(JsonValueKind.Null, after.GetProperty("copy").ValueKind);
        Assert.Equal([(1, 0L, 1920L, null), (2, 3840, 5760, "Ответ")], Read(after, "file").Phrases.Phrases.Select(static phrase => (phrase.Number, phrase.Span.Onset.Value, phrase.Span.End.Value, phrase.Name)));
    }

    [Fact]
    public void A_later_builds_copy_here_goes_beside_and_the_online_one_takes_its_place()
    {
        // The same with the later build's copy on this iPad: merged, it stayed read-only here and the next download lost it.
        Project @base = Piece();
        Project here = Later(WithIdeas(@base, Idea("o_here", "Here.")));
        Project online = WithIdeas(@base, Idea("o_online", "Online."));

        JsonElement resolved = Resolved(here, "2026-11-27T11:00:00Z", Text(online), @base, sendsFile: true);
        Assert.False(resolved.GetProperty("readOnly").GetBoolean());
        Assert.False(resolved.GetProperty("merged").GetBoolean());
        Assert.Equal(["o_online:Online."], Ideas(Read(resolved, "file")));
        Project copy = Read(resolved, "copy");
        Assert.True(copy.IsReadOnly);
        Assert.Equal("p_0123456789abcdef0123456789abcdef", Read(resolved, "file").Id);
        Assert.NotEqual(here.Id, copy.Id);
        Assert.Equal(["o_here:Here.", "o_later:Later.", "o_online:Online."], AfterTheNextDownload(resolved, Text(WithIdeas(online, Idea("o_later", "Later.")))));
    }
}