using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;
using static MotiffLab.MusicCore.Tests.Facade.LabelsFacadeTests;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// A labelled place moved through the facade (<c>labels.edit</c>: <c>move</c>, <c>exchange</c>; #1434): to other bars with all its
/// labels, or its sign within its own, and the step taken back whatever else changed since.
/// </summary>
public class LabelsMoveFacadeTests
{
    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened as piece 1 for each test.</summary>
    public LabelsMoveFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), "{}")).GetProperty("piece").GetInt32());

    private JsonElement Edit(string request) => Call(_facade, "labels.edit", request);

    private void Add(long onset, long end, string name, int day = 14) =>
        Edit($$"""{"add": {"place": {"onset": {{onset}}, "end": {{end}}}, "name": "{{name}}"}, "now": "2026-12-{{day}}T09:00:00Z"}""");

    [Fact]
    public void A_place_is_moved_with_all_its_labels_and_the_step_goes_back_whatever_was_put_since()
    {
        Add(2880, 5760, "перелёт левой");
        Add(2880, 5760, "сексты", 15);
        Add(7200, 10080, "Сексты", 16);

        JsonElement moved = Edit("""{"move": {"place": {"onset": 2880, "end": 5760}, "to": {"onset": 7200, "end": 10080}}}""");
        // The place led to carries each label once, put when the earlier was.
        Assert.Equal([(7200L, 10080L, ["перелёт левой", "сексты"])], Places(moved));
        Assert.Equal("2026-12-15T09:00:00.0000000+00:00", moved.GetProperty("places")[0].GetProperty("labels")[1].GetProperty("at").GetString());

        Add(0, 960, "трель", 17);
        static string exchange(string taken, string put) => $$"""{"exchange": {"taken": {{taken}}, "put": {{put}} } }""";
        (string before, string after) = (moved.GetProperty("previous").GetRawText(), moved.GetProperty("state").GetRawText());
        JsonElement undone = Edit(exchange(after, before));
        Assert.Equal([(0L, 960L, ["трель"]), (2880L, 5760L, ["перелёт левой", "сексты"]), (7200L, 10080L, ["сексты"])], Places(undone));
        Assert.Equal([(0L, 960L, ["трель"]), (7200L, 10080L, ["перелёт левой", "сексты"])], Places(Edit(exchange(before, after))));

        // One of the labels moved is no longer there: the step is refused and nothing changes.
        Edit("""{"remove": {"place": {"onset": 7200, "end": 10080}, "name": "сексты"}}""");
        Assert.Equal("unavailable", Error(_facade, "labels.edit", exchange(after, before)));
        Assert.Equal(2, Call(_facade, "labels").GetProperty("state").GetArrayLength());
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"move": {"place": {"onset": 0, "end": 960}, "to": {"onset": 0, "end": 99999999}}}"""));
    }

    [Fact]
    public void A_sign_led_within_its_place_stands_there_for_all_its_labels_until_the_place_moves()
    {
        Add(2880, 5760, "перелёт левой");
        Add(2880, 5760, "сексты", 15);

        JsonElement led = Edit("""{"move": {"place": {"onset": 2880, "end": 5760}, "sign": {"tick": 3360, "above": -250}}}""");
        Assert.Equal("""{"tick":3360,"above":-250}""", led.GetProperty("places")[0].GetProperty("sign").GetRawText());
        Assert.Equal([(2880L, 5760L, ["перелёт левой", "сексты"])], Places(led));
        // A state an answer gave holds the sign, so a step restores it.
        Edit("""{"delete": "сексты"}""");
        JsonElement back = Edit($$"""{"exchange": {"taken": [], "put": {{led.GetProperty("state").GetRawText()}} } }""");
        Assert.Equal(led.GetProperty("state").GetRawText(), back.GetProperty("state").GetRawText());

        JsonElement moved = Edit("""{"move": {"place": {"onset": 2880, "end": 5760}, "to": {"onset": 0, "end": 2880}}}""");
        Assert.False(moved.GetProperty("places")[0].TryGetProperty("sign", out _));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"move": {"place": {"onset": 0, "end": 2880}, "sign": {"tick": 3360}}}"""));
    }
}