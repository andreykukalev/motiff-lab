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
    public void The_musicians_words_are_offered_tidied(string question, string? before, string text)
    {
        JsonElement answer = Offer(Asked(question, before), text);

        Assert.True(answer.GetProperty("ok").GetBoolean(), answer.ToString());
        Assert.Equal("offer", answer.GetProperty("kind").GetString());
        Assert.Equal(text, answer.GetProperty("action").GetProperty("text").GetString());
    }

    /// <summary>What the assistant concluded, or a sense turned round, never becomes the musician's observation.</summary>
    [Theory]
    [InlineData("Если мелодия качается на полутон, а бас стоит, это держит напряжение, как у Шопена.", "«Шопена»")]
    [InlineData("Если мелодия качается на полутон, это не держит напряжение.", "«не»")]
    [InlineData("Если мелодия качается на полутон 3 раза, это держит напряжение.", "«3»")]
    public void Words_the_musician_did_not_say_are_refused(string text, string unsaid)
    {
        JsonElement answer = Offer(Asked(Said), text);

        Refused(answer, unsaid);
    }

    [Theory]
    [InlineData("Почему здесь так напряжённо, если бас стоит?")]
    [InlineData("Which note holds the tension while the bass stands?")]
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