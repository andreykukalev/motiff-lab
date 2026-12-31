using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Запись рядом» of a draft (build 1.37, #1152; canvas DR-12, B-36): the sound of the place's stretch, its recognised notes, and what is kept of it.</summary>
public class DraftBesideFacadeTests
{
    private const string Now = """ "now": "2026-12-31T10:00:00Z" """;

    private static JsonElement Beside(MusicCoreFacade facade, string fields)
    {
        Call(facade, "drafts.beside", $$"""{"draft": "d_0001", {{Now}}, {{fields}}}""");
        return Lanes(facade).GetProperty("recording");
    }

    private static JsonElement Lanes(MusicCoreFacade facade) => Call(facade, "drafts.lanes", """{"draft": "d_0001"}""");

    private static MusicCoreFacade Drafted()
    {
        MusicCoreFacade facade = DraftNewOnRecordingFacadeTests.Opened();
        Call(facade, "drafts.add", $$"""{"bars": {"first": 1, "last": 4}, {{Now}}}""");
        return facade;
    }

    private static string Text(JsonElement of, string name) => of.GetProperty(name).GetString()!;

    private static string Recording(MusicCoreFacade facade) => Saved(facade).Originals.Single(static each => each.Kind == MusicCore.Pieces.OriginalKind.Audio).Id;

    [Fact]
    public void The_sound_lies_beside_where_the_recognised_notes_are_and_the_notes_are_shown_as_a_row_that_is_no_try()
    {
        MusicCoreFacade facade = Drafted();
        JsonElement found = Call(facade, "drafts.findOnRecording", """{"draft": "d_0001", "place": "pl_0001"}""").GetProperty("found")[0].GetProperty("ms").Clone();

        JsonElement sound = Beside(facade, $$""" "original": "{{Recording(facade)}}" """);
        Assert.Equal(("sound", found.GetRawText(), false, true, JsonValueKind.Null), (Text(sound, "show"), sound.GetProperty("ms").GetRawText(), sound.GetProperty("own").GetBoolean(), sound.GetProperty("heard").GetBoolean(), sound.GetProperty("row").ValueKind));

        JsonElement notes = Beside(facade, """ "show": "notes" """);
        Assert.Equal(("notes", "recording"), (Text(notes, "show"), Text(notes.GetProperty("row"), "variant")));
        Assert.True(Lanes(facade).GetProperty("plain").GetBoolean());
        Assert.Equal(["v_0001", "recording"], Call(facade, "drafts.notation", """{"draft": "d_0001"}""").GetProperty("rows").EnumerateArray().Select(static row => Text(row, "variant")));
        Assert.True(Call(facade, "drafts.open", """{"draft": "d_0001", "variant": "recording"}""").GetProperty("piece").GetInt32() > 0);
        Assert.Single(Saved(facade).FindDraft("d_0001")!.Variants);
    }

    [Fact]
    public void The_stretch_the_musician_set_is_kept_in_the_file_through_other_changes_and_undone()
    {
        MusicCoreFacade facade = Drafted();
        string id = Recording(facade);
        Beside(facade, $$""" "original": "{{id}}" """);
        Beside(facade, """ "ms": {"from": 1000, "to": 9000} """);
        Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "octave": 1}""");

        Assert.Equal(new MusicCore.Projects.Drafts.DraftBeside(id) { Milliseconds = (1000, 9000) }, Saved(facade).FindDraft("d_0001")!.Beside);
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Call(facade, "drafts.undo", """{"draft": "d_0001"}""");
        Assert.False(Lanes(facade).GetProperty("recording").GetProperty("own").GetBoolean());

        Assert.Equal(JsonValueKind.Null, Beside(facade, """ "original": null """).ValueKind);
        Assert.Null(Saved(facade).FindDraft("d_0001")!.Beside);
    }

    [Theory]
    [InlineData(""" "original": "org_none" """, "badRequest")]
    [InlineData(""" "original": "{0}", "ms": {"from": 5, "to": 5} """, "badRequest")]
    [InlineData(""" "original": "{0}", "show": "both" """, "badRequest")]
    public void What_is_no_recording_no_stretch_and_no_view_is_refused(string fields, string error)
    {
        MusicCoreFacade facade = Drafted();

        Assert.Equal(error, Error(facade, "drafts.beside", $$"""{"draft": "d_0001", {{Now}}, {{fields.Replace("{0}", Recording(facade), StringComparison.Ordinal)}}}"""));
    }

    [Fact]
    public void Of_a_recording_not_recognised_yet_no_stretch_is_known_and_no_notes_are_shown()
    {
        MusicCoreFacade facade = DraftNewOnRecordingFacadeTests.Opened(heard: false);
        Call(facade, "sources.original.add", """{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "now": "2026-11-20T10:30:00Z"}""");
        Call(facade, "drafts.add", $$"""{"bars": {"first": 1, "last": 4}, {{Now}}}""");

        JsonElement sound = Beside(facade, $$""" "original": "{{Recording(facade)}}" """);

        Assert.Equal((JsonValueKind.Null, false), (sound.GetProperty("ms").ValueKind, sound.GetProperty("heard").GetBoolean()));
        Assert.Equal("unavailable", Error(facade, "drafts.beside", $$"""{"draft": "d_0001", {{Now}}, "show": "notes"}"""));
    }
}
