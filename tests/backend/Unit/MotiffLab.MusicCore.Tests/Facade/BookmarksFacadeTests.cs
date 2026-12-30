using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The bookmarks as «Закладки» uses them (assignment of 29 December 2026, part 1, NT-02 to NT-06; #1440): one put back
/// after it was taken out is the one it was, a blank name leaves the bars alone, a phrase's boundary moved takes its
/// bookmark along, and the bookmarks of a piece of an earlier build keep their names and categories through all of it.
/// </summary>
public class BookmarksFacadeTests
{
    private static readonly byte[] s_file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));

    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened in Russian as piece 1 for each test.</summary>
    public BookmarksFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", s_file, """{"id": "p_marks", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement[] Add(string place, string more = "") =>
        List(Call(_facade, "bookmark.add", $$"""{"span": {{place}}, "now": "2026-12-30T10:00:00Z"{{more}}}"""));

    private static JsonElement[] List(JsonElement answer) => [.. answer.GetProperty("bookmarks").EnumerateArray()];

    private (long Onset, long End, string Title, bool Named)[] Kept() => [.. List(Call(_facade, "bookmarks")).Select(static bookmark => (
        bookmark.GetProperty("span").GetProperty("onset").GetInt64(),
        bookmark.GetProperty("span").GetProperty("end").GetInt64(),
        bookmark.GetProperty("title").GetString()!,
        bookmark.GetProperty("named").GetBoolean()))];

    private void Edit(string request) => Call(_facade, "phrases.edit", request);

    /// <summary>The step <paramref name="edit"/> answered taken back or done again, as the app sends it.</summary>
    private void Step(JsonElement edit, bool redo)
    {
        (string to, string from) = redo ? ("", "previous") : ("previous", "");
        string Of(string side, string what) => edit.GetProperty((side, what) switch { ("", _) => what, (_, "state") => side, _ => side + "Bookmarks" }).GetRawText();
        Edit($$"""{"restore": {{Of(to, "state")}}, "expected": {{Of(from, "state")}}, "bookmarks": {{Of(to, "bookmarks")}}, "expectedBookmarks": {{Of(from, "bookmarks")}}}""");
    }

    private (long Onset, long End)[] Places() => [.. Kept().Select(static bookmark => (bookmark.Onset, bookmark.End))];

    [Fact]
    public void A_bookmark_taken_out_and_put_back_is_the_one_it_was_with_its_name_category_and_place_in_the_order()
    {
        Add("""{"onset": 0, "end": 2880}""");
        Add("""{"onset": 2880, "end": 5760}""", ", \"title\": \"Трудное место\", \"category\": \"teacher\"");
        JsonElement[] before = Add("""{"onset": 5760, "end": 8640}""");

        JsonElement answer = Call(_facade, "bookmark.remove", $$"""{"id": "{{before[1].GetProperty("id").GetString()}}"}""");
        Assert.Equal(2, List(answer).Length);
        string removed = answer.GetProperty("removed").GetRawText();
        JsonElement[] after = List(Call(_facade, "bookmark.add", $$"""{"restore": {{removed}}}"""));
        Assert.Equal(before.Select(static bookmark => bookmark.GetRawText()), after.Select(static bookmark => bookmark.GetRawText()));

        // Put back twice, it would be there twice; and with fewer there now it goes to the end.
        Assert.Equal("badRequest", Error(_facade, "bookmark.add", $$"""{"restore": {{removed}}}"""));
        foreach (JsonElement bookmark in after)
        {
            Call(_facade, "bookmark.remove", $$"""{"id": "{{bookmark.GetProperty("id").GetString()}}"}""");
        }

        Assert.Equal("Трудное место", Assert.Single(List(Call(_facade, "bookmark.add", $$"""{"restore": {{removed}}}"""))).GetProperty("title").GetString());
        Assert.Equal("badRequest", Error(_facade, "bookmark.add", """{"restore": {"id": "b_x", "title": "A", "category": "teacher", "createdAt": "2026-12-30T10:00:00.0000000+00:00", "index": 0}}"""));
    }

    [Fact]
    public void A_bookmark_with_no_name_is_told_so_and_a_blank_name_takes_the_name_away()
    {
        string id = Add("""{"onset": 2880, "end": 5760}""")[0].GetProperty("id").GetString()!;
        Assert.False(Kept()[0].Named);

        Call(_facade, "bookmark.change", $$"""{"id": "{{id}}", "title": " Левая рука "}""");
        Assert.Equal(("Левая рука", true), (Kept()[0].Title, Kept()[0].Named));
        Call(_facade, "bookmark.change", $$"""{"id": "{{id}}", "title": "  "}""");
        Assert.StartsWith("такты", Kept()[0].Title, StringComparison.Ordinal);
        Assert.False(Kept()[0].Named);
    }

    [Fact]
    public void A_boundary_moved_takes_the_bookmarks_of_the_phrases_beside_it_and_its_undo_brings_them_back()
    {
        Edit("""{"start": 2880}""");
        Edit("""{"start": 5760}""");
        Edit("""{"split": 4320}""");
        Add("""{"onset": 0, "end": 2880}""", ", \"title\": \"Тема\"");
        Add("""{"onset": 2880, "end": 5760}""");
        Add("""{"onset": 2880, "end": 4320}""");
        Add("""{"onset": 4320, "end": 5760}""");
        Add("""{"onset": 1440, "end": 2880}""", ", \"title\": \"Свои такты\"");
        (long, long, string, bool)[] before = Kept();

        JsonElement moved = Call(_facade, "phrases.edit", """{"move": {"from": 2880, "to": 1440}}""");
        Assert.Equal([(0L, 1440L), (1440L, 5760L), (1440L, 4320L), (4320L, 5760L), (1440L, 2880L)], Kept().Select(static bookmark => (bookmark.Onset, bookmark.End)));
        // The name stays, and one with no name goes by the bars it is at now.
        Assert.Equal(["Тема", "Свои такты"], Kept().Where(static bookmark => bookmark.Named).Select(static bookmark => bookmark.Title));
        Assert.NotEqual(before[1].Item3, Kept()[1].Title);

        Step(moved, redo: false);
        Assert.Equal(before, Kept());

        // A part's boundary the same way.
        Edit("""{"move": {"from": 4320, "to": 3360}}""");
        Assert.Equal([(2880L, 5760L), (2880L, 3360L), (3360L, 5760L)], Kept()[1..4].Select(static bookmark => (bookmark.Onset, bookmark.End)));
    }

    /// <summary>Undo and Redo take back the step itself: a bookmark it left alone stays, also where a phrase came to lie on its bars.</summary>
    [Fact]
    public void Undo_and_Redo_of_a_boundary_moved_leave_a_bookmark_the_step_did_not_move()
    {
        Edit("""{"start": 2880}""");
        Add("""{"onset": 0, "end": 1440}""", ", \"title\": \"Свои такты\"");
        Add("""{"onset": 0, "end": 2880}""", ", \"title\": \"Тема\"");
        JsonElement moved = Call(_facade, "phrases.edit", """{"move": {"from": 2880, "to": 1440}}""");
        Assert.Equal([(0L, 1440L), (0L, 1440L)], Places());

        Step(moved, redo: false);
        Assert.Equal([(0L, 1440L), (0L, 2880L)], Places());

        // One on the bars the phrase comes to lie on again.
        Add("""{"onset": 1440, "end": 2880}""");
        Step(moved, redo: true);
        Assert.Equal([(0L, 1440L), (0L, 1440L), (1440L, 2880L)], Places());

        // One put on the phrase since the step goes with the phrase, one taken out is not missed.
        Call(_facade, "bookmark.remove", $$"""{"id": "{{List(Call(_facade, "bookmarks"))[1].GetProperty("id").GetString()}}"}""");
        Add("""{"onset": 0, "end": 1440}""", ", \"title\": \"Новая\"");
        Step(moved, redo: false);
        Assert.Equal([(0L, 1440L), (1440L, 2880L), (0L, 2880L)], Places());
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"restore": {{moved.GetProperty("state").GetRawText()}}, "expected": {{moved.GetProperty("previous").GetRawText()}}, "bookmarks": [{"id": "b_1"}]}"""));
    }

    /// <summary>A phrase longer than a selection: its bookmark is what a tap on the phrase selects, and so is an older one over the whole of it.</summary>
    [Fact]
    public void The_bookmark_of_a_phrase_grown_past_a_selection_is_what_a_tap_on_the_phrase_selects()
    {
        Edit("""{"start": 5760}""");
        Add("""{"onset": 0, "end": 5760}""");
        JsonElement moved = Call(_facade, "phrases.edit", """{"move": {"from": 5760, "to": 60000}}""");
        JsonElement selectable = moved.GetProperty("phrases")[0].GetProperty("selectable");
        Assert.True(selectable.GetProperty("end").GetInt64() < 60000, "the phrase is longer than a selection");

        JsonElement bookmark = Assert.Single(List(Call(_facade, "bookmarks")));
        Assert.Equal(selectable.GetRawText(), bookmark.GetProperty("span").GetRawText());
        Assert.Equal(selectable.GetRawText(), bookmark.GetProperty("selectable").GetRawText());
        Call(_facade, "select", $$"""{"span": {{bookmark.GetProperty("selectable").GetRawText()}}}""");
        Step(moved, redo: false);
        Assert.Equal([(0L, 5760L)], Places());

        // The form of an older build keeps a whole section, however long.
        JsonElement older = Add("""{"onset": 0, "end": 60000}""")[1];
        Assert.Equal(60000, older.GetProperty("span").GetProperty("end").GetInt64());
        Assert.Equal(selectable.GetRawText(), older.GetProperty("selectable").GetRawText());
    }

    [Fact]
    public void A_phrase_taken_away_divided_or_named_leaves_its_bookmark_on_its_bars()
    {
        Edit("""{"start": 2880}""");
        Edit("""{"start": 5760}""");
        Add("""{"onset": 2880, "end": 5760}""");
        (long, long, string, bool)[] before = Kept();

        Edit("""{"name": {"at": 2880, "name": "Вторая"}}""");
        Edit("""{"start": 4320}""");
        Edit("""{"remove": 4320}""");
        Edit("""{"remove": 5760}""");
        Edit("""{"remove": 2880}""");
        Assert.Equal(before, Kept());
    }

    /// <summary>
    /// Pieces of earlier builds (the project files kept as they were written), opened and worked on as this build does: a
    /// bookmark added, taken out and put back, and every old one is saved with the name, category and place it had.
    /// </summary>
    [Theory]
    [InlineData("v15-worked")]
    [InlineData("v17-worked")]
    [InlineData("v18-anchors")]
    public void The_bookmarks_of_a_piece_of_an_earlier_build_keep_their_names_and_categories(string golden)
    {
        byte[] file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", golden + ".motiff.json"));
        Bookmark[] old = [.. ProjectFile.Read(file).Bookmarks];
        Assert.NotEmpty(old);

        int piece = Json(_facade.Open(golden + ".motiff.json", file, """{"language": "ru"}""")).GetProperty("piece").GetInt32();
        JsonElement Ask(string call, string request) => Json(_facade.Call(piece, call, request));
        Ask("bookmark.add", """{"span": {"onset": 0, "end": 960}, "now": "2026-12-30T10:00:00Z"}""");
        foreach (Bookmark bookmark in old)
        {
            JsonElement removed = Ask("bookmark.remove", $$"""{"id": "{{bookmark.Id}}"}""").GetProperty("removed");
            Ask("bookmark.add", $$"""{"restore": {{removed.GetRawText()}}}""");
        }

        Ask("phrases.edit", """{"start": 960}""");
        Project saved = ProjectFile.Read(System.Text.Encoding.UTF8.GetBytes(_facade.Call(piece, "project.save")));
        Assert.Equal(old, saved.Bookmarks.Take(old.Length));
        Assert.Equal(old.Length + 1, saved.Bookmarks.Count);
    }
}