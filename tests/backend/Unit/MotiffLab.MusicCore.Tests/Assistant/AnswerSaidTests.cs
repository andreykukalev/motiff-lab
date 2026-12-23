using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;

using static MotiffLab.MusicCore.Tests.Assistant.Answered;
using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>The sentences of an answer that are the app's own, where the model only marks that they stand (decision record 0045, sections 5 and 6).</summary>
public class AnswerSaidTests
{
    private static readonly JsonElement s_context = ContextOf("""{"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "Am, такт 2, доля 1", "shows": "Am", "bars": {"from": 2, "to": 2}}""");

    private static AssistantAnswer Check(string text, params ToolOutcome[] results) => AnswerCheck.Check(text, s_context, results, Words.Russian)!.Answer;

    [Fact]
    public void Off_the_subject_is_the_whole_answer_or_nothing()
    {
        AssistantAnswer off = Check("[[offSubject]] Я не говорю о погоде.");
        Assert.True(off.OffSubject);
        Assert.Empty(off.Lead);

        AssistantAnswer answered = Check("[[offSubject]]\nЗдесь [[chord.2.1]].");
        Assert.False(answered.OffSubject);
        Assert.Equal("Ваша фраза «» тихая.", Line(Check("Ваша фраза «[[offSubject]]» тихая.").Lead));
        Assert.Equal("Здесь [Am → chord.2.1].", Line(answered.Lead));
    }

    [Fact]
    public void What_was_done_is_the_apps_line_and_stands_only_where_an_action_was_asked_for()
    {
        ToolOutcome acted = new("c1", "app.play", Json("""{"tool": "app.play", "kind": "act", "ok": true, "action": {}}"""));
        ToolOutcome couldNot = new("c1", "app.repeat", Json("""{"tool": "app.repeat", "kind": "act", "ok": false, "told": true, "refusal": "Приложение не смогло это сделать и само сказало музыканту почему."}"""));

        // The model's own sentence for it is not kept.
        Assert.Equal("", Line(Check("[[done]] Готово, играю.", acted).Inlines));
        Assert.True(Check("[[done]]", acted).Done);
        Assert.Equal((true, ""), (Check("[[done]] Не вышло.", couldNot).Done, Line(Check("[[done]] Не вышло.", couldNot).Inlines)));

        // A card with the musician's words says itself what it is; a refused one showed nothing.
        Assert.True(Check("[[done]]", new ToolOutcome("c1", "observation.offer", Json("""{"tool": "observation.offer", "kind": "offer", "ok": true, "action": {"text": "Бас стоит."}}"""))).Done);
        Assert.Null(AnswerCheck.Check("[[done]]", s_context, [new ToolOutcome("c1", "observation.offer", Json("""{"tool": "observation.offer", "kind": "offer", "ok": false, "refusal": "Музыкант не говорил «бас»."}"""))], Words.Russian));

        // Nothing was asked of the app: it did nothing, whatever the model says.
        Assert.Null(AnswerCheck.Check("[[done]]", s_context, [], Words.Russian));
        Assert.False(Check("[[done]]\nГотово.").Done);

        // A question beside the request is answered after it.
        AssistantAnswer both = Check("[[done]]\n\nЭто [[chord.2.1]].\n\n{notes}", acted);
        Assert.True(both.Done);
        Assert.Equal("Это [Am → chord.2.1].", Line(both.Lead));
        AssistantAnswer known = Check("[[done]]\n\nСпокойным шагом.\n\n{knowledge}", acted);
        Assert.Equal((true, "Спокойным шагом."), (known.Done, Line(known.Lead)));
    }

    /// <summary>The app never hears of a call music-core refused, so only the model can say so.</summary>
    [Fact]
    public void What_music_core_refused_is_said_by_the_model()
    {
        ToolOutcome acted = new("c1", "app.play", Json("""{"tool": "app.play", "kind": "act", "ok": true}"""));
        ToolOutcome refused = new("c2", "mark.boundary", Json("""{"tool": "mark.boundary", "kind": "mark", "ok": false, "refusal": "Там уже стоит граница фразы."}"""));
        const string Said = "[[done]]\n\nГраницу не поставил: там уже стоит граница фразы.\n\n{plain}";

        AssistantAnswer both = Check(Said, acted, refused);
        Assert.Equal((true, "Границу не поставил: там уже стоит граница фразы."), (both.Done, Line(both.Lead)));

        AssistantAnswer only = Check(Said, refused);
        Assert.Equal((false, "Границу не поставил: там уже стоит граница фразы."), (only.Done, Line(only.Lead)));
        Assert.Null(AnswerCheck.Check("[[done]]", s_context, [refused], Words.Russian));
    }
}