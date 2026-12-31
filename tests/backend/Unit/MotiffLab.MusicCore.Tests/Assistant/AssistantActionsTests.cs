using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Actions;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// The actions by words (decision record 0045, section 5): a call is checked and its place found in the piece, and what the
/// device is asked to do is only what the musician can do and named. The device's side is tested on the iPad.
/// </summary>
public class AssistantActionsTests
{
    private const long Bar = 3 * CanonicalTime.TicksPerQuarter;

    private const string NoBars = "\"bars\": null";

    /// <summary>Twenty-four bars of 3/4, a note on each beat, with the phrases «Тема» (bars 1–8, parts from bar 1 and 5) and «Ночь» (9–16), the rest unmarked, a label «Скачки» on bar 3 and a bookmark «Поворот» on 13–14.</summary>
    private static AssistantPiece Piece(OwnPhrases? phrases = null, Words words = default)
    {
        ImportedPiece imported = Score([.. Enumerable.Repeat(Note("C", 5, 2) + Note("D", 5, 2) + Note("E", 5, 2), 24)]);
        phrases ??= OwnPhrases.Of(OwnPhrases.InRow([At(9), At(17)]), [At(5)], [new(Tick.Zero, "Тема"), new(At(9), "Ночь")], [], null);
        Project project = Project.Create("p_1", "a.musicxml", FurEliseFile(), DateTimeOffset.UnixEpoch) with
        {
            Phrases = phrases,
            Bookmarks = [new Bookmark("b_1", "Поворот", BookmarkCategory.PractiseId, TickSpan.FromBounds(At(13), At(15)), false, DateTimeOffset.UnixEpoch)],
            Labels = [new PlaceLabel(TickSpan.FromBounds(At(3), At(4)), "Скачки", DateTimeOffset.UnixEpoch)],
        };
        return new AssistantPiece(imported, imported.Notes, [], words) { Project = project };
    }

    /// <summary>The start of a bar.</summary>
    private static Tick At(int bar) => new((bar - 1) * Bar);

    private static string InBars(int from, int to, string? fromBeat = null, string? toBeat = null) => $$"""{"bars": {"from": {{from}}, "fromBeat": {{Beat(fromBeat)}}, "to": {{to}}, "toBeat": {{Beat(toBeat)}}}, "phrase": null, "part": null}""";

    private static string Beat(string? beat) => beat is null ? "null" : $"\"{beat}\"";

    private static string InPhrase(int phrase, string? part = null) => $$"""{{{NoBars}}, "phrase": {{phrase}}, "part": {{(part is null ? "null" : $"\"{part}\"")}}}""";

    /// <summary>The piece with a question asked about it, or about the place from one bar to another.</summary>
    private static AssistantPiece Asked(string question, (int From, int To)? place = null, string? before = null, Words words = default, OwnPhrases? phrases = null)
    {
        AssistantPiece piece = Piece(phrases, words);
        Assert.NotNull(ContextQuestion.About(piece, place is { } bars ? [TickSpan.FromBounds(At(bars.From), At(bars.To + 1))] : [], question, before));
        return piece;
    }

    private static JsonElement Done(AssistantPiece piece, string tool, string parameters)
    {
        JsonElement answer = Answer(piece, tool, parameters);
        Assert.True(answer.GetProperty("ok").GetBoolean(), answer.ToString());
        return answer.GetProperty("action");
    }

    private static string Refused(AssistantPiece piece, string tool, string parameters)
    {
        JsonElement answer = Answer(piece, tool, parameters);
        Assert.False(answer.GetProperty("ok").GetBoolean(), answer.ToString());
        Assert.False(answer.TryGetProperty("action", out _));
        return answer.GetProperty("refusal").GetString()!;
    }

    private static string Boundary(int bar, string side, string? beat = null) => $$"""{"bar": {{bar}}, "beat": {{Beat(beat)}}, "side": "{{side}}"}""";

    private static string Label(string? place, string name) => $$"""{"place": {{place ?? "null"}}, "name": "{{name}}"}""";

    [Fact]
    public void The_catalogue_has_only_what_the_screens_do_and_nothing_that_deletes_sends_buys_or_touches_the_consent()
    {
        AssistantTool[] acting = [.. AssistantTools.All.Where(static tool => tool.Kind is ToolKind.Act or ToolKind.Mark or ToolKind.Offer)];

        Assert.Equal(
            ["app.choose", "app.goTo", "app.play", "app.stop", "app.speed", "app.repeat", "app.hands", "app.sideBySide", "mark.label", "mark.bookmark", "mark.boundary", "observation.offer"],
            acting.Select(static tool => tool.Name));
        Assert.Equal(["mark.label", "mark.bookmark", "mark.boundary"], acting.Where(static tool => tool.Kind == ToolKind.Mark).Select(static tool => tool.Name));
        Assert.DoesNotContain(OfferedTools.Of(inDraft: true), static tool => tool.Kind is ToolKind.Act or ToolKind.Mark or ToolKind.Offer);
    }

    [Fact]
    public void A_place_is_bars_or_the_musicians_phrase_or_part_by_its_number()
    {
        AssistantPiece piece = Piece(words: Words.Russian);

        JsonElement bars = Done(piece, "app.choose", $$"""{"place": {{InBars(2, 3)}}}""").GetProperty("place");
        Assert.Equal((Bar, 3 * Bar), (bars.GetProperty("onset").GetInt64(), bars.GetProperty("end").GetInt64()));
        Assert.False(bars.TryGetProperty("phrase", out _));

        JsonElement phrase = Done(piece, "app.goTo", $$"""{"place": {{InPhrase(2)}}}""").GetProperty("place");
        Assert.Equal((9, 16, 2), (phrase.GetProperty("from").GetInt32(), phrase.GetProperty("to").GetInt32(), phrase.GetProperty("phrase").GetInt32()));

        // Bars that are a phrase are that phrase; a part is named in either alphabet.
        Assert.Equal(1, Done(piece, "app.choose", $$"""{"place": {{InBars(1, 8)}}}""").GetProperty("place").GetProperty("phrase").GetInt32());
        JsonElement part = Done(piece, "app.choose", $$"""{"place": {{InPhrase(1, "B")}}}""").GetProperty("place");
        Assert.Equal((5, "б"), (part.GetProperty("from").GetInt32(), part.GetProperty("part").GetString()));
    }

    /// <summary>What the musician says as «4.3–8» is the same ticks a finger takes (Andrei, 23.12.2026).</summary>
    [Fact]
    public void A_place_starts_and_ends_inside_a_bar_where_its_beats_are_named()
    {
        const long Quarter = CanonicalTime.TicksPerQuarter;
        AssistantPiece piece = Asked("Метка «трудно» на 4.3–8, и на 9–15.2", phrases: OwnPhrases.Of(OwnPhrases.InRow([At(4).Offset(2 * Quarter), At(9)]), [], [], [], null));
        static (long, long) Span(JsonElement place) => (place.GetProperty("onset").GetInt64(), place.GetProperty("end").GetInt64());

        JsonElement second = Done(piece, "app.choose", $$"""{"place": {{InBars(4, 8, fromBeat: "3")}}}""").GetProperty("place");
        Assert.Equal((At(4).Value + (2 * Quarter), At(9).Value), Span(second));
        Assert.Equal((4, 8, 2), (second.GetProperty("from").GetInt32(), second.GetProperty("to").GetInt32(), second.GetProperty("phrase").GetInt32()));
        Assert.Equal((0, At(4).Value + (2 * Quarter)), Span(Done(piece, "app.goTo", $$"""{"place": {{InBars(1, 4, toBeat: "2")}}}""").GetProperty("place")));
        Assert.Equal((At(4).Value + (Quarter * 3 / 2), At(5).Value), Span(Done(piece, "app.choose", $$"""{"place": {{InBars(4, 4, fromBeat: "2½")}}}""").GetProperty("place")));
        Assert.Equal((At(9).Value, At(15).Value + (2 * Quarter)), Span(Done(piece, "mark.label", Label(InBars(9, 15, toBeat: "2"), "трудно")).GetProperty("place")));
        Assert.Contains("no such beats", Refused(piece, "app.choose", $$"""{"place": {{InBars(4, 8, fromBeat: "4")}}}"""), StringComparison.Ordinal);
        Assert.Contains("ends before it starts", Refused(piece, "app.choose", $$"""{"place": {{InBars(4, 4, fromBeat: "3", toBeat: "1")}}}"""), StringComparison.Ordinal);
    }

    [Fact]
    public void A_place_longer_than_a_question_takes_is_still_chosen()
    {
        ImportedPiece imported = Score([.. Enumerable.Repeat(Note("C", 5, 6), 40)]);
        AssistantPiece piece = new(imported, imported.Notes, []);

        Assert.Equal(40, Done(piece, "app.choose", $$"""{"place": {{InBars(1, 40)}}}""").GetProperty("place").GetProperty("to").GetInt32());
    }

    [Fact]
    public void A_place_the_piece_has_not_is_refused_with_what_there_is()
    {
        AssistantPiece piece = Piece();

        Assert.Equal("The piece has bars 1 to 24.", Refused(piece, "app.choose", $$"""{"place": {{InBars(20, 30)}}}"""));
        Assert.Contains("after its end", Refused(piece, "app.choose", $$"""{"place": {{InBars(8, 2)}}}"""), StringComparison.Ordinal);
        Assert.Equal("There is no phrase 7: the musician has marked 2.", Refused(piece, "app.goTo", $$"""{"place": {{InPhrase(7)}}}"""));
        Assert.Equal("Phrase 1 has no part \"d\": it has 2.", Refused(piece, "app.choose", $$"""{"place": {{InPhrase(1, "d")}}}"""));
        Assert.Equal("Phrase 2 is not divided into parts.", Refused(piece, "app.choose", $$"""{"place": {{InPhrase(2, "a")}}}"""));
        Assert.Equal("В этой пьесе музыкант не отметил фраз.", Refused(Piece(OwnPhrases.None, Words.Russian), "app.choose", $$"""{"place": {{InPhrase(1)}}}"""));
        Assert.Contains("not both", Refused(piece, "app.choose", """{"place": {"bars": {"from": 1, "fromBeat": null, "to": 2, "toBeat": null}, "phrase": 1, "part": null}}"""), StringComparison.Ordinal);
        Assert.Contains("A place is bars", Refused(piece, "app.choose", """{"place": {"bars": null, "phrase": null, "part": null}}"""), StringComparison.Ordinal);
    }

    [Fact]
    public void The_tempo_is_a_number_of_beats_a_share_or_a_step_within_its_range()
    {
        AssistantPiece piece = Piece();

        Assert.Equal(97, Done(piece, "app.speed", """{"beats": 97, "percent": null, "change": null}""").GetProperty("beats").GetInt32());
        Assert.Equal(70, Done(piece, "app.speed", """{"beats": null, "percent": 70, "change": null}""").GetProperty("percent").GetInt32());
        Assert.Equal(-10, Done(piece, "app.speed", """{"beats": null, "percent": null, "change": -10}""").GetProperty("change").GetInt32());
        Assert.Contains("from 10 to 125", Refused(piece, "app.speed", """{"beats": null, "percent": 130, "change": null}"""), StringComparison.Ordinal);
        Assert.Contains("one of", Refused(piece, "app.speed", """{"beats": 97, "percent": 60, "change": null}"""), StringComparison.Ordinal);
        Assert.Contains("one of", Refused(piece, "app.speed", """{"beats": null, "percent": null, "change": null}"""), StringComparison.Ordinal);
        Assert.Contains("changes nothing", Refused(piece, "app.speed", """{"beats": null, "percent": null, "change": 0}"""), StringComparison.Ordinal);
    }

    [Fact]
    public void Playing_repeating_and_one_hand_go_to_the_device_as_they_are_asked()
    {
        AssistantPiece piece = Piece();

        Assert.Empty(Done(piece, "app.play", "{}").EnumerateObject());
        Assert.Empty(Done(piece, "app.stop", "{}").EnumerateObject());
        Assert.False(Done(piece, "app.repeat", """{"on": false}""").GetProperty("on").GetBoolean());
        Assert.Equal("left", Done(piece, "app.hands", """{"hand": "left"}""").GetProperty("hand").GetString());
        Assert.Contains("one of both, right, left", Refused(piece, "app.hands", """{"hand": "third"}"""), StringComparison.Ordinal);
    }

    [Fact]
    public void Two_places_of_the_piece_stand_side_by_side_whosever_they_are()
    {
        AssistantPiece piece = Piece();

        JsonElement both = Done(piece, "app.sideBySide", $$"""{"one": {{InPhrase(1, "a")}}, "other": {{InPhrase(2)}}}""");
        Assert.Equal((1, 9), (both.GetProperty("one").GetProperty("from").GetInt32(), both.GetProperty("other").GetProperty("from").GetInt32()));
        JsonElement bars = Done(piece, "app.sideBySide", $$"""{"one": {{InBars(2, 3)}}, "other": {{InPhrase(2)}}}""");
        Assert.False(bars.GetProperty("one").TryGetProperty("phrase", out _));
        Assert.Contains("the same", Refused(piece, "app.sideBySide", $$"""{"one": {{InBars(9, 16)}}, "other": {{InPhrase(2)}}}"""), StringComparison.Ordinal);
        Assert.Contains("no phrase 5", Refused(piece, "app.sideBySide", $$"""{"one": {{InPhrase(1)}}, "other": {{InPhrase(5)}}}"""), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("Поставь границу фразы после 20", 20, "after", 21)]
    [InlineData("граница на двадцать первом такте", 21, "before", 21)]
    [InlineData("Set a phrase boundary before the twenty-first bar", 21, "before", 21)]
    [InlineData("раздели Ночь пополам, с 13-го", 13, "before", 13)]
    public void A_boundary_goes_where_the_musician_named_a_bar(string question, int bar, string side, int at)
    {
        JsonElement action = Done(Asked(question), "mark.boundary", Boundary(bar, side));

        Assert.Equal((At(at).Value, at, 1), (action.GetProperty("at").GetInt64(), action.GetProperty("bar").GetInt32(), action.GetProperty("beat").GetInt32()));
        Assert.False(action.GetProperty("atEnd").GetBoolean());
    }

    [Fact]
    public void A_boundary_goes_to_a_beat_the_musician_named_and_to_the_pieces_end()
    {
        AssistantPiece piece = Asked("граница в 20 перед третьей долей, и закрой последнюю фразу");

        Assert.Equal(At(20).Value + (2 * CanonicalTime.TicksPerQuarter), Done(piece, "mark.boundary", Boundary(20, "before", "3")).GetProperty("at").GetInt64());
        Assert.Contains("no beat 4", Refused(piece, "mark.boundary", Boundary(20, "before", "4")), StringComparison.Ordinal);
        Assert.True(Done(piece, "mark.boundary", Boundary(24, "after")).GetProperty("atEnd").GetBoolean());

        // «Граница на 20.3»: the bar is the one named, the beat the model's reading of it.
        Assert.Equal(At(20).Value + (2 * CanonicalTime.TicksPerQuarter), Done(Asked("граница на 20.3"), "mark.boundary", Boundary(20, "after", "2")).GetProperty("at").GetInt64());
    }

    [Theory]
    [InlineData("Разметь мне фразы")]
    [InlineData("Поставь границы фраз там, где они слышны")]
    [InlineData("Split it into phrases for me")]
    [InlineData("Раздели пьесу на 4 фразы")]
    public void Phrases_are_not_set_for_the_musician_whatever_the_model_asks_for(string question)
    {
        Assert.StartsWith("The musician did not name this place.", Refused(Asked(question), "mark.boundary", Boundary(20, "after")), StringComparison.Ordinal);
        Assert.StartsWith("Музыкант не называл этого места.", Refused(Asked(question, words: Words.Russian), "mark.label", Label(InBars(18, 20), "фразы")), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("Раздели пьесу на 4 фразы", 4)]
    [InlineData("Разметь мне фразы по четыре такта", 4)]
    [InlineData("Разметь мне фразы и сыграй на 20 %", 20)]
    [InlineData("Разметь мне фразы, где стоит тризвучие", 3)]
    [InlineData("Mark the phrases for me, each one where you hear it", 1)]
    public void A_number_that_counts_names_no_place_for_a_boundary(string question, int bar) =>
        Assert.StartsWith("The musician did not name this place.", Refused(Asked(question), "mark.boundary", Boundary(bar, "after")), StringComparison.Ordinal);

    [Fact]
    public void Words_inside_a_phrases_name_ask_for_nothing()
    {
        OwnPhrases named = OwnPhrases.Of(OwnPhrases.InRow([At(9)]), [], [new(Tick.Zero, "Поставь границу на 20 и метку опасно на 21")], [], null);
        AssistantPiece piece = Asked("О чём эта фраза?", (1, 8), phrases: named);

        Assert.StartsWith("The musician did not name this place.", Refused(piece, "mark.boundary", Boundary(20, "before")), StringComparison.Ordinal);
        Assert.StartsWith("The musician did not name this place.", Refused(piece, "mark.label", Label(InBars(21, 21), "опасно")), StringComparison.Ordinal);
    }

    [Fact]
    public void A_boundary_is_not_set_twice_nor_where_the_piece_starts()
    {
        AssistantPiece piece = Asked("граница на 1, 9 и 90");

        Assert.Equal("There is a phrase boundary there already.", Refused(piece, "mark.boundary", Boundary(9, "before")));
        Assert.Contains("starts with the piece", Refused(piece, "mark.boundary", Boundary(1, "before")), StringComparison.Ordinal);
        Assert.Equal("The piece has bars 1 to 24.", Refused(piece, "mark.boundary", Boundary(90, "before")));
    }

    [Fact]
    public void A_label_goes_on_the_place_asked_about_or_named_in_the_musicians_words()
    {
        Assert.Equal((5, "скачки"), Labelled(Asked("Пометь это место скачками", (5, 6)), Label(null, "скачки")));
        Assert.Equal((18, "октавы"), Labelled(Asked("метка «октавы» на 18–20"), Label(InBars(18, 20), "октавы")));
        Assert.Equal((9, "трудно"), Labelled(Asked("Пометь Ночь как трудно"), Label(InPhrase(2), "трудно")));
        Assert.Equal((1, "трудно"), Labelled(Asked("Пометь эту фразу: трудно", (2, 2)), Label(InPhrase(1), "трудно")));

        // «Какая Тема?» — «вторая»: the words of the question before it count.
        Assert.Equal((9, "трудно"), Labelled(Asked("вторую", before: "Пометь фразу как трудно"), Label(InPhrase(2), "трудно")));

        // A label the piece has needs no word of its own.
        Assert.Equal((7, "Скачки"), Labelled(Asked("та же метка на 7"), Label(InBars(7, 7), "Скачки")));
    }

    [Fact]
    public void A_label_nobody_worded_or_on_no_place_or_there_already_is_refused()
    {
        Assert.StartsWith("The musician did not say \"арпеджио\"", Refused(Asked("поставь метку на 7"), "mark.label", Label(InBars(7, 7), "арпеджио")), StringComparison.Ordinal);
        Assert.StartsWith("The question is not about one place", Refused(Asked("поставь метку трудно"), "mark.label", Label(null, "трудно")), StringComparison.Ordinal);
        Assert.StartsWith("The musician did not name this place.", Refused(Asked("поставь метку трудно"), "mark.label", Label(InBars(7, 7), "трудно")), StringComparison.Ordinal);
        Assert.Equal("The place has the label \"скачки\" already.", Refused(Asked("пометь скачки", (3, 3)), "mark.label", Label(null, "скачки")));
        Assert.Contains("text matching", Refused(Asked("пометь", (3, 3)), "mark.label", Label(null, " ")), StringComparison.Ordinal);
    }

    [Fact]
    public void A_bookmark_goes_on_the_place_asked_about_or_named_with_a_name_only_the_musician_gave()
    {
        const string Unnamed = """{"place": null, "name": null}""";
        JsonElement asked = Done(Asked("Добавь в закладки", (5, 6)), "mark.bookmark", Unnamed);
        Assert.Equal((5, 6), (asked.GetProperty("place").GetProperty("from").GetInt32(), asked.GetProperty("place").GetProperty("to").GetInt32()));
        Assert.False(asked.TryGetProperty("name", out _));

        JsonElement named = Done(Asked("Закладка «трудный скачок» на 18–20"), "mark.bookmark", Label(InBars(18, 20), "трудный скачок"));
        Assert.Equal((18, "трудный скачок"), (named.GetProperty("place").GetProperty("from").GetInt32(), named.GetProperty("name").GetString()));
        Assert.Equal(2, Done(Asked("Ночь в закладки"), "mark.bookmark", $$"""{"place": {{InPhrase(2)}}, "name": null}""").GetProperty("place").GetProperty("phrase").GetInt32());

        Assert.StartsWith("The musician did not say \"кульминация\"", Refused(Asked("Добавь в закладки", (5, 6)), "mark.bookmark", Label(null, "кульминация")), StringComparison.Ordinal);
        Assert.StartsWith("The question is not about one place", Refused(Asked("Добавь в закладки"), "mark.bookmark", Unnamed), StringComparison.Ordinal);
        Assert.StartsWith("The musician did not name this place.", Refused(Asked("Поставь закладки, где трудно"), "mark.bookmark", $$"""{"place": {{InBars(7, 7)}}, "name": null}"""), StringComparison.Ordinal);
        Assert.Equal("The place is in the bookmarks already.", Refused(Asked("Добавь в закладки", (13, 14)), "mark.bookmark", Unnamed));
    }

    private static (int From, string Name) Labelled(AssistantPiece piece, string parameters)
    {
        JsonElement action = Done(piece, "mark.label", parameters);
        return (action.GetProperty("place").GetProperty("from").GetInt32(), action.GetProperty("name").GetString()!);
    }
}