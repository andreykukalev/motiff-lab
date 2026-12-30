using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

using MotiffLab.MusicCore.Tests.PaperLayout;
using MotiffLab.MusicCore.Tests.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Размер нот» of the versions before 1.28 on the facade: `lines` tells it as "former" until the piece's lines are written
/// down, which end it, or for as long as «Как сейчас» is offered, whose lines stood at it (decision record 0047).
/// </summary>
public class LargerNotesFacadeTests
{
    /// <summary>The file version 1.27 (project file 26) saved of eight bars with the notes at 130 %.</summary>
    private static byte[] Enlarged()
    {
        var facade = new MusicCoreFacade();
        facade.Open("eight.musicxml", PrintedScore.Xml(8, []), """{"id": "p_larger", "now": "2026-12-20T10:00:00Z"}""");
        JsonObject file = JsonNode.Parse(SavedFile(facade))!.AsObject();
        file = GoldenFiles.AsSavedBefore28(file, 26);
        file["workspace"]!["largerNotes"] = 3;
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    private static MusicCoreFacade Opened(byte[] file)
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open("p_larger" + ProjectFile.Extension, file, """{"id": "p_larger"}""")).TryGetProperty("error", out _));
        return facade;
    }

    [Fact]
    public void The_former_size_is_told_until_the_lines_are_written_down()
    {
        MusicCoreFacade facade = Opened(Enlarged());
        Assert.Equal(130, Call(facade, "lines").GetProperty("former").GetInt32());
        Assert.Equal(130, Call(Opened(SavedFile(facade)), "lines").GetProperty("former").GetInt32());

        JsonElement set = Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 4}""");

        Assert.Equal(JsonValueKind.Null, set.GetProperty("former").ValueKind);
        Assert.False(Json(Encoding.UTF8.GetString(SavedFile(facade))).GetProperty("workspace").TryGetProperty("largerNotes", out _));
    }

    [Fact]
    public void A_refused_choice_keeps_it()
    {
        MusicCoreFacade facade = Opened(Enlarged());

        Assert.Equal("unavailable", Error(facade, "lines.set", """{"choice": "source"}"""));

        Assert.Equal(130, Call(facade, "lines").GetProperty("former").GetInt32());
    }

    /// <summary>A later build's copy pulled from online is written again as it came (SyncRequest): its step 25 is not brought to 10.</summary>
    [Fact]
    public void A_later_builds_copy_pulled_from_online_keeps_its_step_as_it_came()
    {
        JsonObject file = JsonNode.Parse(GoldenFiles.Kept("v29-future.motiff.json"))!.AsObject();
        file["workspace"]!["largerNotes"] = 25;

        JsonElement pulled = Json(new MusicCoreFacade().Call(0, "project.pulled", JsonSerializer.Serialize(new { file = file.ToJsonString() })));

        Assert.True(pulled.GetProperty("readOnly").GetBoolean());
        Assert.Equal(25, Json(pulled.GetProperty("file").GetString()!).GetProperty("workspace").GetProperty("largerNotes").GetInt32());
    }
}