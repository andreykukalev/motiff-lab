using MotiffLab.MusicCore.Assistant.Actions;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// Which numbers in the musician's words name a place for a mark (decision record 0045, sections 4 and 5): bars and phrases
/// they named, and never a number that counts, sets the speed or stands inside another word.
/// </summary>
public class NamedNumbersTests
{
    private static string Bars(string question, string? before = null) => string.Join(' ', NamedNumbers.Of(question, before).Bars.Order());

    private static string Phrases(string question, string? before = null) => string.Join(' ', NamedNumbers.Of(question, before).Phrases.Order());

    [Theory]
    [InlineData("Поставь границу фразы после 20", "20")]
    [InlineData("После 20 поставь границу", "20")]
    [InlineData("граница на двадцать первом такте", "21")]
    [InlineData("Поставь границу после двадцатого такта", "20")]
    [InlineData("Set a phrase boundary before the twenty-first bar", "21")]
    [InlineData("Put a boundary after bar 12", "12")]
    [InlineData("раздели Ночь пополам, с 13-го", "13")]
    [InlineData("Сделай фразу с 5 по 8", "5 8")]
    [InlineData("Сделай фразу с 4.3 по 8", "4 8")]
    [InlineData("Поставь границу на 4.3", "4")]
    [InlineData("Метка на 0.3–4.2½: трудно", "0 4")]
    [InlineData("Сделай фразу с пятого по восьмой", "5 8")]
    [InlineData("Отметь фразу 5–8", "5 8")]
    [InlineData("Mark bars 5 to 8 as a phrase", "5 8")]
    [InlineData("граница на 1, 9 и 90", "1 9 90")]
    [InlineData("граница в 20 перед третьей долей", "20")]
    [InlineData("Границы перед 5 и перед 9", "5 9")]
    [InlineData("с 5 начинается новая фраза", "5")]
    [InlineData("метка «октавы» на 18–20", "18 20")]
    [InlineData("Сыграй Тему и поставь метку «трудно» на 7", "7")]
    [InlineData("Сыграй с 5 по 8 и пометь как трудно", "5 8")]
    [InlineData("Сделай фразу из тактов 5–8, на 60 %", "5 8")]
    [InlineData("Пометь 5–8 как трудно", "5 8")]
    [InlineData("Mark 5–8 as hard", "5 8")]
    [InlineData("Отметь 5-8", "5 8")]
    [InlineData("5–8 пометь как трудно", "5 8")]
    [InlineData("Поставь метку «трудно» 5–8", "5 8")]
    [InlineData("Сделай 5–8 фразой", "5 8")]
    [InlineData("Сделай 5–8 одной фразой", "5 8")]
    [InlineData("Make 5–8 a phrase", "5 8")]
    [InlineData("Фразы: 1–8, 9–16, 17–24", "1 8 9 16 17 24")]
    [InlineData("Раздели пьесу на фразы 1–8, 9–16 и 17–24", "1 8 9 16 17 24")]
    [InlineData("Split the piece into phrases 1–8 and 9–16", "1 8 9 16")]
    [InlineData("На 20 поставь границу", "20")]
    [InlineData("Метка на 5–8: трудно", "5 8")]
    [InlineData("Замедли и на 20 поставь границу", "20")]
    [InlineData("Границы на 5 и на 9", "5 9")]
    [InlineData("Сыграй с 5 по 8, на 60, и разметь мне фразы", "5 8")]
    [InlineData("Сыграй с 5 по 8 и на 60 и разметь мне фразы", "5 8")]
    [InlineData("Повтори с 5 по 8, до 100, и разметь мне фразы", "5 8")]
    [InlineData("Сыграй после 8, на 60, и разметь мне фразы", "8")]
    [InlineData("Play from 5 to 8, at 60, and mark the phrases for me", "5 8")]
    [InlineData("Поставь границы после 8 и на 16", "8 16")]
    [InlineData("Раздели Тему с 13", "13")]
    [InlineData("Между 5 и 9 поставь метку", "5 9")]
    [InlineData("Сделай фразу с 5 до 8", "5 8")]
    [InlineData("Новая фраза начинается на 9", "9")]
    [InlineData("Put a boundary at 12 and play at 60", "12")]
    [InlineData("Поставь границу после 8 и метроном на 60", "8")]
    [InlineData("Пометь с 5 до 8 как трудно", "5 8")]
    [InlineData("Play from 5 to 8 and mark it as hard", "5 8")]
    [InlineData("Добавь 5–8 в закладки", "5 8")]
    [InlineData("Сохрани 5–8 в закладки", "5 8")]
    [InlineData("Добавь место 5–8 в закладки", "5 8")]
    [InlineData("Save 5–8 to bookmarks", "5 8")]
    [InlineData("Закладка на 7", "7")]
    [InlineData("На 7 закладку", "7")]
    [InlineData("Поставь закладку на 5–8: трудно", "5 8")]
    [InlineData("Bookmark 5–8", "5 8")]
    [InlineData("Add 5–8 to my bookmarks", "5 8")]
    public void A_bar_named_beside_its_word_or_after_a_preposition_is_named(string question, string bars) => Assert.Equal(bars, Bars(question));

    [Theory]
    [InlineData("Раздели пьесу на 4 фразы")]
    [InlineData("Раздели пьесу на четыре")]
    [InlineData("Разметь мне фразы по четыре такта")]
    [InlineData("Разметь мне фразы по 4 такта")]
    [InlineData("Разметь фразы через каждые 8 тактов")]
    [InlineData("Разметь мне фразы и сыграй на 20 %")]
    [InlineData("Разметь мне фразы и сыграй на 20")]
    [InlineData("Разметь мне фразы и сыграй помедленнее, на двадцать процентов")]
    [InlineData("Замедли на 20 и разметь мне фразы")]
    [InlineData("Разметь мне фразы, где стоит тризвучие")]
    [InlineData("Разметь мне фразы и повтори их 3 раза")]
    [InlineData("Разметь мне фразы на второй доле")]
    [InlineData("Mark the phrases for me, each one where you hear it")]
    [InlineData("Split the piece into 4 phrases")]
    [InlineData("Split it into phrases of 4 bars")]
    [InlineData("Mark a phrase every four bars")]
    [InlineData("Поставь метку «после 20»")]
    [InlineData("Поставь метроном на 60 и разметь мне фразы")]
    [InlineData("Убавь на 20 и разметь мне фразы")]
    [InlineData("Убавь до 20 и разметь мне фразы")]
    [InlineData("Увеличь с 60 до 80 и разметь мне фразы")]
    [InlineData("Поставь на 60 и разметь мне фразы")]
    [InlineData("Убавь с 80 на 60 и разметь мне фразы")]
    [InlineData("Замедли, с 80 на 60, и разметь мне фразы")]
    [InlineData("Темп: с 80 на 60. Разметь мне фразы")]
    [InlineData("Играй с 80 на 60 и разметь мне фразы")]
    [InlineData("Slow down, from 80, and mark the phrases for me")]
    [InlineData("Сделай фразу тише на 20 и разметь мне фразы")]
    [InlineData("Сделай фразу на 60 и разметь мне фразы")]
    [InlineData("Начни фразу медленней на 20 и разметь остальные")]
    [InlineData("Turn the phrase down from 80 to 60 and mark the phrases for me")]
    [InlineData("Громкость между 60 и 80, и разметь мне фразы")]
    [InlineData("Играй с 60 на метрономе и разметь мне фразы")]
    [InlineData("Пометь это место, на 60 я не успеваю")]
    [InlineData("Сделай 60–70 и разметь мне фразы")]
    [InlineData("Set it to 60 and mark the phrases for me")]
    [InlineData("Turn it down to 40 and mark the phrases for me")]
    [InlineData("Разметь мне фразы на 60")]
    [InlineData("Mark the phrases for me at 60")]
    [InlineData("Поставь границу фразы и сыграй на 60")]
    [InlineData("Сыграй место с меткой «трудно» на 60")]
    [InlineData("Раздели пьесу на 4–8 фраз")]
    [InlineData("Сделай 5–8 фраз")]
    [InlineData("Пометь доли 2–3")]
    [InlineData("Поставь закладку и сыграй на 60")]
    [InlineData("Покажи 5 закладок")]
    [InlineData("Добавь 5 закладок")]
    [InlineData("Добавь 2–3 закладки")]
    [InlineData("Добавь 2–3 метки")]
    [InlineData("")]
    public void A_number_that_counts_or_says_something_else_names_no_place(string question)
    {
        Assert.Equal("", Bars(question));
        Assert.Equal("", Phrases(question));
    }

    [Theory]
    [InlineData("Пометь фразу 2 как трудно", "2")]
    [InlineData("Пометь вторую фразу как трудно", "2")]
    [InlineData("Пометь часть 1б", "1")]
    [InlineData("Label the second phrase", "2")]
    [InlineData("Пометь две фразы", "")]
    public void A_phrase_is_named_by_which_it_is(string question, string phrases) => Assert.Equal(phrases, Phrases(question));

    [Fact]
    public void An_answer_that_is_a_number_names_what_was_asked_for()
    {
        Assert.Equal("2", Phrases("вторую", before: "Пометь Тему как трудно"));
        Assert.Equal("20", Bars("После двадцатого, пожалуйста", before: "Поставь границу"));
        Assert.Equal("4 8", Bars("4 и 8", before: "Поставь границы"));
        Assert.Equal("", Bars("вторую"));
        Assert.Equal("", Bars("сыграй 4 такта", before: "Поставь границу"));
    }

    [Theory]
    [InlineData("с пятого по восьмой", "с 5-й по 8-й")]
    [InlineData("на сто двадцать третьем", "на 123-й")]
    [InlineData("от 17-го до сорок второго", "от 17-го до 42-й")]
    [InlineData("the ninth and the fifty-first", "the 9-й and the 51-й")]
    [InlineData("трёх, шестнадцатый, пять, восемь", "3, 16-й, 5, 8")]
    [InlineData("тризвучие, сотня, четверть, пятно, семья", "тризвучие, сотня, четверть, пятно, семья")]
    public void A_numbers_own_forms_are_read_in_digits(string said, string digits) => Assert.Equal(digits, SpokenNumbers.InDigits(said));

    /// <summary>A question may hold 1000 characters (<c>TurnRequest.MaxQuestion</c>): the longest is read, never timed out.</summary>
    [Theory]
    [InlineData("1 и ")]
    [InlineData("на 1-2 и ")]
    [InlineData("двадцать ")]
    [InlineData("раздели на ")]
    [InlineData("«")]
    public void A_long_question_is_read(string piece) => Assert.NotNull(NamedNumbers.Of(string.Concat(Enumerable.Repeat(piece, 1000 / piece.Length)), "x"));
}