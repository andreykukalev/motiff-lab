using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>The places a question names in words, whose notes go with it (Andrei's answers of 2026-12-22): only what the musician named.</summary>
public class QuestionPlacesTests
{
    /// <summary>Für Elise with phrases over bars 1–4 (named «Вопрос», its parts 1–2 and 3–4), 5–8 and 9–16, and a bookmark on 20–22.</summary>
    internal static AssistantPiece Worked(Words words = default)
    {
        ImportedPiece piece = FurElise();
        Tick End(int bar) => piece.Meter.GetBar(bar).Span.End;
        TickSpan Bars(int from, int to) => TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, End(to));
        Project project = Project.Create("p_worked", "FurElise.musicxml", FurEliseFile(), DateTimeOffset.UnixEpoch) with
        {
            Phrases = OwnPhrases.Of(OwnPhrases.InRow([End(4), End(8), End(16)]), [End(2)], [new PhraseName(Tick.Zero, "Вопрос")], [new PhraseName(End(2), "ответ")], null),
            Bookmarks = [new Bookmark("b_0001", "Трудный ход", BookmarkCategory.PractiseId, Bars(20, 22), FromPhrase: false, DateTimeOffset.UnixEpoch)],
            Labels = [new PlaceLabel(Bars(5, 5), "растяжка", DateTimeOffset.UnixEpoch)],
        };
        return new AssistantPiece(piece, piece.Notes, [], words) { Project = project };
    }

    private static string Named(string question, (int, int)? place = null) =>
        string.Join(' ', QuestionPlaces.Of(question, Worked(), place is { } bars ? [bars] : [(105, 105)]).Stretches.Select(static run => $"{run.First}-{run.Last}"));

    [Theory]
    [InlineData("Чем это отличается от 17–20?", "17-20")]
    [InlineData("Чем это отличается от 17 - 20.", "17-20")]
    [InlineData("Сравни с тактами 9–12 и 14", "9-12 14-14")]
    [InlineData("How do bars 3 to 6 differ?", "3-6")]
    [InlineData("Что в 12-м такте?", "12-12")]
    [InlineData("Сравни с фразой 2", "5-8")]
    [InlineData("Чем это отличается от 4.3–8?", "4-8")]
    [InlineData("Сравни с тактами 9–15.2", "9-15")]
    [InlineData("Сравни фразы 1 и 3", "0-4 9-16")]
    [InlineData("Сравни фразы 2–3", "5-16")]
    [InlineData("Чем часть 1б отличается от 1а?", "3-4")]
    [InlineData("What is in phrase 1b?", "3-4")]
    [InlineData("Почему «Вопрос» звучит открыто?", "0-4")]
    [InlineData("А ответ?", "3-4")]
    [InlineData("Как играть трудный ход?", "20-22")]
    [InlineData("Что происходит с 17 по 20 такт?", "17-20")]
    [InlineData("Что происходит с 17-го по 20-й такт?", "17-20")]
    [InlineData("Что в тактах с 17 по 20?", "17-20")]
    [InlineData("Сыграй такты с 5 по 8", "5-8")]
    [InlineData("Сравни 17 и 20 такты", "17-17 20-20")]
    [InlineData("Чем отличаются 17-й и 20-й такты?", "17-17 20-20")]
    [InlineData("Что значит такт №5?", "5-5")]
    [InlineData("Куда идёт 2-я фраза?", "5-8")]
    [InlineData("Сравни 2-ю и 3-ю фразы", "5-16")]
    [InlineData("What happens in measures 17 through 20?", "17-20")]
    [InlineData("How is it different from 17–20?", "17-20")]
    [InlineData("Compare 5–8 with 17–20", "5-8 17-20")]
    [InlineData("Сравни 17\u201120 такты", "17-20")]
    [InlineData("Чем отличаются 5–8 и 17–20?", "5-8 17-20")]
    [InlineData("Сравни это место и 17–20", "17-20")]
    [InlineData("Чем это отличается от 17–20 тактов?", "17-20")]
    [InlineData("Почему в такте 5 диссонанс?", "5-5")]
    [InlineData("Что происходит после 4 такта?", "4-4")]
    [InlineData("в такте 5, 2 доля", "5-5")]
    [InlineData("В 5 такте 2 доля", "5-5")]
    [InlineData("На долях 2 и 3 такта 5", "5-5")]
    [InlineData("В такте 5 — 3 ноты?", "5-5")]
    [InlineData("В такте 5 и 2 доля", "5-5")]
    [InlineData("такты 5–8, 10 раз", "5-8")]
    [InlineData("Сыграть такты 5–8, 10–12 раз", "5-8")]
    [InlineData("Чем такты 5 и 8 отличаются?", "5-5 8-8")]
    [InlineData("На странице 2 такт 5", "5-5")]
    [InlineData("Сравни фразу 2, 3 раза", "5-8")]
    public void Bars_phrases_parts_and_names_name_their_places(string question, string bars) => Assert.Equal(bars, Named(question));

    [Theory]
    [InlineData("Что здесь происходит?")]
    [InlineData("Играть в темпе 60–80?")]
    [InlineData("Играть 60–80 bpm?")]
    [InlineData("Почему пальцы 3–5?")]
    [InlineData("Сыграть 3-4 раза?")]
    [InlineData("Написано в 1810–1812 годах")]
    [InlineData("Размер 3/8?")]
    [InlineData("Что во второй части? А в части 2?")]
    [InlineData("Сравни с фразой 9")]
    [InlineData("Такт 900")]
    [InlineData("Какой это вопросник?")]
    [InlineData("Где в пьесе растяжка?")]
    [InlineData("Что на долях 2–3?")]
    [InlineData("Почему ноты 3–5 такие?")]
    [InlineData("Это ступени 5–7?")]
    [InlineData("Почему здесь октавы 3–4?")]
    [InlineData("Выучу за 3–4 дня?")]
    [InlineData("Похоже на соч. 27–2?")]
    [InlineData("Сравни с соч. 27–2")]
    [InlineData("Сравни ноты 3–5 и 7–9")]
    [InlineData("Чем ноты 3–5 отличаются от 7–9?")]
    [InlineData("Сравни 3–4 и 5–6 доли")]
    [InlineData("Сравни 5–7 ступени")]
    [InlineData("Поднять темп с 60–80?")]
    [InlineData("Период из 8 тактов?")]
    [InlineData("Через 2 такта?")]
    [InlineData("Почему в такте 2 доли?")]
    [InlineData("Сыграть фразу 2 раза?")]
    [InlineData("Сыграть фразу 2–3 раза?")]
    [InlineData("Считать такт 3/8?")]
    [InlineData("Is it 4 bars long?")]
    [InlineData("")]
    public void What_is_no_place_of_the_piece_names_none(string question) => Assert.Equal("", Named(question));

    /// <summary>A question may hold 1000 characters (<c>TurnRequest.MaxQuestion</c>): a list as long is read, never timed out.</summary>
    [Theory]
    [InlineData("1 и ")]
    [InlineData("1-2 и ")]
    [InlineData("5-й и ")]
    [InlineData("с 5 по 8 ")]
    public void A_long_list_of_numbers_with_no_word_names_no_place(string piece) =>
        Assert.Equal("", Named(string.Concat(Enumerable.Repeat(piece, 1000 / piece.Length))));

    [Fact]
    public void The_places_named_count_apart_from_the_place_asked_about_and_more_than_32_bars_are_too_long()
    {
        Assert.Equal("17-20", Named("Чем 5–8 отличаются от 17–20?", (5, 8)));
        Assert.Equal("9-10", Named("А такты 7–10?", (5, 8)));

        Assert.False(QuestionPlaces.Of("Такты 9–40?", Worked(), [(1, 8)]).TooLong);
        Assert.True(QuestionPlaces.Of("Такты 9–41?", Worked(), [(1, 8)]).TooLong);
        Assert.False(QuestionPlaces.Of("Такты 1–40?", Worked(), [(1, 8)]).TooLong);
    }
}