using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>«Запомни это» (brief 4.14.9; decision record 0045, section 7): a card is shown only when the musician asked for it, and only with their own words.</summary>
public class ObservationOfferTests
{
    private const string Said = "Запомни: если мелодия качается на полутон, а бас стоит, это держит напряжение без смены аккорда";

    private static AssistantPiece Asked(string question, string? before = null, string language = "ru")
    {
        AssistantPiece piece = new(FurElise(), FurElise().Notes, [], Words.For(language));
        Assert.NotNull(ContextQuestion.About(piece, null, AskScope.Selection, question, before));
        return piece;
    }

    private static JsonElement Offer(AssistantPiece piece, string text) => Answer(piece, "observation.offer", JsonSerializer.Serialize(new { text }));

    private static void Refused(JsonElement answer, string why)
    {
        Assert.False(answer.GetProperty("ok").GetBoolean());
        Assert.False(answer.TryGetProperty("action", out _));
        Assert.Contains(why, answer.GetProperty("refusal").GetString(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(Said, null, "Если мелодия качается на полутон, а бас стоит, это держит напряжение без смены аккорда.")]
    [InlineData("Запомни это", "Похоже, бас на месте держит напряжение, верно?", "Бас на месте держит напряжение.")]
    [InlineData("запиши в мои наблюдения что в такте пять шесть седьмая ступень тянет вниз", null, "В такте 5–6 седьмая ступень тянет вниз.")]
    [InlineData("Remember: a still bass does not calm the line", null, "A still bass does not calm the line.")]
    [InlineData("Please write this down: leaps want a slower hand", null, "Leaps want a slower hand.")]
    [InlineData("Can you make a note: thirds sound warmer low", null, "Thirds sound warmer low.")]
    [InlineData("Запомни: размер три четверти держит", null, "Размер 3/4 держит.")]
    [InlineData("Remember: six eighths wants a lilt", null, "6/8 wants a lilt.")]
    [InlineData("Запомни: играть в темпе шестьдесят, три раза подряд", null, "Играть в темпе 60, 3 раза подряд.")]
    [InlineData("Remember: practise at sixty, three times", null, "Practise at 60, 3 times.")]
    [InlineData("Keep it.", "The still bass holds the tension, right?", "The still bass holds the tension.")]
    public void The_musicians_words_are_offered_tidied(string question, string? before, string text)
    {
        JsonElement answer = Offer(Asked(question, before), text);

        Assert.True(answer.GetProperty("ok").GetBoolean(), answer.ToString());
        Assert.Equal("offer", answer.GetProperty("kind").GetString());
        Assert.Equal(text, answer.GetProperty("action").GetProperty("text").GetString());
    }

    /// <summary>However loosely they ask, the musician does not have to say it again.</summary>
    [Theory]
    [InlineData("Запоминай: бас стоит")]
    [InlineData("Отметь себе: бас стоит")]
    [InlineData("Заметь себе: бас стоит")]
    [InlineData("Зафиксируй: бас стоит")]
    [InlineData("Добавь в мои заметки: бас стоит")]
    [InlineData("Не забудь: бас стоит")]
    [InlineData("Не забывай: бас стоит")]
    [InlineData("Не забыть: бас стоит")]
    [InlineData("Пометь себе: бас стоит")]
    [InlineData("Добавим: бас стоит")]
    [InlineData("Добавляй в список: бас стоит")]
    public void Any_words_that_ask_to_keep_it_are_a_request(string question) =>
        Assert.True(Offer(Asked(question), "Бас стоит.").GetProperty("ok").GetBoolean());

    [Theory]
    [InlineData("Add this to my notes: the bass stands")]
    [InlineData("Put this in my notes: the bass stands")]
    [InlineData("Take notes: the bass stands")]
    [InlineData("Write this: the bass stands")]
    [InlineData("Don't forget: the bass stands")]
    [InlineData("Keep this: the bass stands")]
    [InlineData("Keep that: the bass stands")]
    [InlineData("Keep it: the bass stands")]
    [InlineData("Add a note: the bass stands")]
    [InlineData("Add a note to self: the bass stands")]
    [InlineData("Leave a note: the bass stands")]
    public void And_so_in_English(string question) =>
        Assert.True(Offer(Asked(question, language: "en"), "The bass stands.").GetProperty("ok").GetBoolean());

    /// <summary>No word is added to what the musician said, a «не» neither. A word left out is theirs to see on the card.</summary>
    [Theory]
    [InlineData("Если мелодия качается на полутон, а бас стоит, это держит напряжение, как у Шопена.", "«Шопена»")]
    [InlineData("Если мелодия качается на полутон, это не держит напряжение.", "«не»")]
    [InlineData("Если мелодия качается на полутон 3 раза, это держит напряжение.", "«3»")]
    [InlineData("Если мелодия качается на 4 полутона, это держит напряжение.", "«4»")]
    public void Words_the_musician_did_not_say_are_refused(string text, string unsaid)
    {
        JsonElement answer = Offer(Asked(Said), text);

        Refused(answer, unsaid);
    }

    [Theory]
    [InlineData("Почему здесь так напряжённо, если бас стоит?")]
    [InlineData("Почему здесь аккорд с добавленной секстой, если бас стоит?")]
    [InlineData("Why does a note repeat here while the bass stands?")]
    [InlineData("How do I keep it quiet while the bass stands?")]
    [InlineData("What does the still bass add here, and how do I keep it?")]
    [InlineData("Which note holds the tension while the bass stands?")]
    [InlineData("Does the melody get to the top note here while the bass stands?")]
    public void Nothing_is_offered_where_nobody_asked(string question) => Refused(Offer(Asked(question), "Бас стоит."), "ничего запомнить");

    /// <summary>An order inside an observation, or in a phrase's name, is not the musician asking now: the check reads only what they asked.</summary>
    [Fact]
    public void An_order_written_in_an_observation_starts_nothing() =>
        Refused(Offer(Asked("Что здесь с басом?", "О чём моё первое?"), "Запомни, что бас стоит."), "ничего запомнить");

    [Theory]
    [InlineData("\"\"")]
    [InlineData("\"   \"")]
    [InlineData("null")]
    public void No_words_are_no_card(string text) => Assert.False(Answer(Asked(Said), "observation.offer", $$"""{"text": {{text}}}""").GetProperty("ok").GetBoolean());
}