using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Tests.Analysis;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The musician's own phrases through the facade (decision record 0043; contract 18): a piece opens with none, each edit
/// (a boundary set, a phrase divided, a boundary moved or taken away, a name, the place stopped at) is one step that
/// answers the state before it for Undo, an edit never changes the selection, a correction of the notes leaves the
/// phrases where they are, and the shelf's arrows ask where to go.
/// </summary>
public class OwnPhrasesFacadeTests
{
    private const long End = 75600;

    private static readonly byte[] s_file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));

    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened in Russian as piece 1 for each test.</summary>
    public OwnPhrasesFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", s_file, """{"id": "p_marks", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement Edit(string request) => Call(_facade, "phrases.edit", request);

    private static long[] Ticks(JsonElement answer, string list = "ends", string state = "state") =>
        [.. answer.GetProperty(state).GetProperty(list).EnumerateArray().Select(static tick => tick.GetInt64())];

    private static (int Number, long Onset, long End)[] Phrases(JsonElement answer) =>
        [.. answer.GetProperty("phrases").EnumerateArray().Select(static phrase => (phrase.GetProperty("number").GetInt32(), phrase.GetProperty("onset").GetInt64(), phrase.GetProperty("end").GetInt64()))];

    [Fact]
    public void A_piece_opens_with_no_phrases_and_a_boundary_set_makes_the_phrase_that_ends_there()
    {
        JsonElement none = Call(_facade, "phrases");
        Assert.Empty(none.GetProperty("phrases").EnumerateArray());
        Assert.Empty(none.GetProperty("sections").EnumerateArray());

        JsonElement first = Edit("""{"start": 2880}""");
        Assert.Equal([(1, 0L, 2880L)], Phrases(first));
        Assert.Empty(Ticks(first, state: "previous"));

        // A second boundary ends the next phrase, which starts where the first ended; one inside a phrase divides it in two.
        JsonElement second = Edit("""{"start": 5760}""");
        Assert.Equal([(1, 0L, 2880L), (2, 2880L, 5760L)], Phrases(second));
        Assert.Equal([2880L], Ticks(second, state: "previous"));
        Assert.Equal([(1, 0L, 1440L), (2, 1440L, 2880L), (3, 2880L, 5760L)], Phrases(Edit("""{"start": 1440}""")));

        // The last phrase may end with the piece; nothing is marked past it, at its start or before it.
        Assert.Equal(End, Phrases(Edit($$"""{"start": {{End}}}"""))[^1].End);
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"start": {{End + 1}}}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"start": 0}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"start": -480}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"reset": true}"""));
    }

    [Fact]
    public void A_boundary_is_set_at_the_first_note_from_the_tick_asked_and_moved_to_the_note_nearest()
    {
        long[] onsets = [.. PieceImporter.Import("FurElise.musicxml", s_file).Piece!.Notes.Select(static note => note.Span.Onset.Value).Distinct().Order()];
        long between = onsets.First(onset => onset > 2880) - 1;

        long set = Assert.Single(Ticks(Edit($$"""{"start": {{between}}}""")));
        Assert.Equal(onsets.First(onset => onset >= between), set);

        JsonElement moved = Edit($$$"""{"move": {"from": {{{set}}}, "to": {{{onsets.First(onset => onset > set) + 1}}}}}""");
        Assert.Equal([onsets.First(onset => onset > set)], Ticks(moved));
        Assert.Equal([set], Ticks(moved, state: "previous"));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"move": {"from": 11, "to": 480}}"""));
    }

    [Fact]
    public void A_phrase_is_divided_into_lettered_parts_and_a_boundary_taken_away_joins_what_it_divided()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));

        JsonElement divided = Edit("""{"split": 1440}""");

        JsonElement[] parts = [.. divided.GetProperty("phrases")[0].GetProperty("parts").EnumerateArray()];
        Assert.Equal([(0, "а", 0L, 1440L), (1, "б", 1440L, 2880L)], parts.Select(static part => (part.GetProperty("index").GetInt32(), part.GetProperty("letter").GetString()!, part.GetProperty("onset").GetInt64(), part.GetProperty("end").GetInt64())));
        Assert.Empty(divided.GetProperty("phrases")[1].GetProperty("parts").EnumerateArray());
        Assert.Equal([1440L], Ticks(divided, "cuts"));
        // A part's boundary stands inside a phrase: none where nothing is marked.
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"split": 9600}"""));

        Assert.Empty(Edit("""{"remove": 1440}""").GetProperty("phrases")[0].GetProperty("parts").EnumerateArray());
        Assert.Equal([(1, 0L, 5760L)], Phrases(Edit("""{"remove": 2880}""")));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"remove": 2880}"""));
    }

    [Fact]
    public void A_phrase_and_a_part_are_named_and_a_blank_name_takes_the_name_away()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        Edit("""{"split": 4320}""");

        Edit("""{"name": {"at": 2880, "name": " Ответ "}}""");
        JsonElement named = Edit("""{"name": {"at": 4320, "part": true, "name": "повтор"}}""");

        JsonElement answer = named.GetProperty("phrases")[1];
        Assert.Equal("Ответ", answer.GetProperty("name").GetString());
        Assert.Equal([null, "повтор"], answer.GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("name").GetString()));
        Assert.Equal(JsonValueKind.Null, named.GetProperty("phrases")[0].GetProperty("name").ValueKind);
        Assert.Equal(JsonValueKind.Null, Edit("""{"name": {"at": 2880, "name": " "}}""").GetProperty("phrases")[1].GetProperty("name").ValueKind);
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"name": {"at": 1440, "name": "x"}}"""));
    }

    [Fact]
    public void Undo_puts_the_state_before_a_step_back_and_is_refused_once_the_phrases_changed_since()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        JsonElement step = Edit("""{"remove": 2880}""");
        string undo = $$"""{"restore": {{step.GetProperty("previous").GetRawText()}}, "expected": {{step.GetProperty("state").GetRawText()}}}""";

        JsonElement undone = Edit(undo);

        Assert.Equal([2880L, 5760L], Ticks(undone));
        Assert.Equal(step.GetProperty("state").GetRawText(), undone.GetProperty("previous").GetRawText());
        // The same Undo again: the phrases are no longer the ones the step left.
        Assert.Equal("unavailable", Error(_facade, "phrases.edit", undo));
        Assert.Equal([2880L, 5760L], Ticks(Call(_facade, "phrases")));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"restore": {{step.GetProperty("previous").GetRawText()}}}"""));
    }

    [Fact]
    public void The_place_stopped_at_is_remembered_and_the_arrows_go_by_phrases_or_while_in_a_part_by_parts()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760, 10560));
        Edit("""{"split": 4320}""");

        JsonElement remembered = Edit("""{"remember": 4800}""").GetProperty("remembered");
        Assert.Equal((4320L, 5760L, 2, 1), (remembered.GetProperty("onset").GetInt64(), remembered.GetProperty("end").GetInt64(), remembered.GetProperty("phrase").GetInt32(), remembered.GetProperty("part").GetInt32()));

        static (long, long)? Place(JsonElement answer) => answer.GetProperty("place") is { ValueKind: JsonValueKind.Object } place
            ? (place.GetProperty("onset").GetInt64(), place.GetProperty("end").GetInt64())
            : null;
        // From a phrase to the phrase beside it; from a part to the part beside it, then to the next phrase.
        Assert.Equal((2880L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": true}""")));
        Assert.Equal((4320L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 2880, "end": 4320}, "cursor": 0, "after": true}""")));
        Assert.Equal((5760L, 10560L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 4320, "end": 5760}, "cursor": 0, "after": true}""")));
        Assert.Null(Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": false}""")));
        // With no place chosen, from the cursor: back to the last phrase that starts before it, on to the first after it.
        Assert.Equal((2880L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 3000, "after": false}""")));
        Assert.Equal((0L, 2880L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 2880, "after": false}""")));
        Assert.Equal((5760L, 10560L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 3000, "after": true}""")));
        Assert.Equal("badRequest", Error(_facade, "phrases.neighbour", """{"cursor": 0}"""));
    }

    [Fact]
    public void The_sections_of_the_form_are_read_over_the_phrases_each_starting_at_one()
    {
        JsonElement marked = FacadePhrases.Mark(_facade, 1, Phrased.FurElise);

        Assert.Equal(21, marked.GetProperty("phrases").GetArrayLength());
        JsonElement[] sections = [.. marked.GetProperty("sections").EnumerateArray()];
        Assert.Equal("A", sections[0].GetProperty("label").GetString());
        Assert.True(sections.Length > 1);
        (int, long, long)[] phrases = Phrases(marked);
        Assert.All(sections, section => Assert.Contains(phrases, phrase => phrase.Item1 == section.GetProperty("phrase").GetInt32() && phrase.Item2 == section.GetProperty("passage").GetProperty("onset").GetInt64()));
        Assert.Equal(sections.Length, Call(_facade, "dna").GetProperty("form").GetProperty("sections").GetArrayLength());
    }

    [Fact]
    public void An_edit_never_changes_the_selection_even_one_that_was_the_phrase()
    {
        JsonElement selectable = FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760)).GetProperty("phrases")[1].GetProperty("selectable");
        Call(_facade, "select", $$"""{"span": {{selectable.GetRawText()}}}""");

        Edit("""{"remove": 2880}""");

        JsonElement motif = Json(_facade.Call(1, "project.save")).GetProperty("workspace").GetProperty("motifs")[0];
        Assert.Equal(selectable.GetProperty("onset").GetInt64(), motif.GetProperty("onset").GetInt64());
        Assert.Equal(selectable.GetProperty("end").GetInt64() - selectable.GetProperty("onset").GetInt64(), motif.GetProperty("duration").GetInt64());
    }

    [Fact]
    public void A_correction_of_the_notes_leaves_the_musician_s_phrases_where_they_are()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        string state = Edit("""{"split": 1440}""").GetProperty("state").GetRawText();
        string note = Call(_facade, "corrections", """{"bar": 4}""").GetProperty("notes")[0].GetProperty("id").GetString()!;

        Call(_facade, "corrections.remove", $$"""{"bar": 4, "id": "{{note}}"}""");

        JsonElement again = Call(_facade, "phrases");
        Assert.Equal(state, again.GetProperty("state").GetRawText());
        Assert.Equal(2, again.GetProperty("phrases").GetArrayLength());
    }

    [Fact]
    public void The_phrases_are_saved_with_the_piece_and_come_back_when_it_is_opened_again()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        Edit("""{"split": 1440}""");
        Edit("""{"name": {"at": 0, "name": "Вопрос"}}""");
        string state = Edit("""{"remember": 3000}""").GetProperty("state").GetRawText();

        var again = new MusicCoreFacade();
        again.Open("FurElise.motiff.json", SavedFile(_facade), """{"language": "ru"}""");

        Assert.Equal(state, Call(again, "phrases").GetProperty("state").GetRawText());
    }
}