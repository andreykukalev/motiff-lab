using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;

using static MotiffLab.MusicCore.Tests.Assistant.Answered;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// An answer while it is written (docs/assistant-answer.md, "As it is written"): wherever the model's text is cut, what is
/// shown stays as it is up to the whole answer, and nothing half written is ever shown.
/// </summary>
public class AnswerAsWrittenTests
{
    private static readonly JsonElement s_context = ContextOf(
        """
        {"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "Am, такт 2, доля 1", "shows": "Am", "bars": {"from": 2, "to": 2}},
        {"id": "key.1", "kind": "key", "certainty": "inferred", "text": "ля минор, такты 0–20", "shows": "ля минор", "bars": {"from": 0, "to": 20}}
        """,
        """
        , "composer": null, "bars": {"from": 0, "to": 20, "pickup": 3, "beats": [{"fromBar": 0, "beats": 3}]}, "terms": [{"id": "tonic", "name": "тоника", "line": "Дом.", "opens": "keys"}]
        """);

    /// <summary>What a model may write, well marked and badly: each is cut after every one of its characters.</summary>
    public static TheoryData<string> Texts =>
    [
        "Темно из-за [[chord.2.1]] в [[bars:2-4]].\n\n## Что здесь {notes}\nЕсть [[chord.2.1]], и [[term.tonic|тоника]].\n\n## Почему {reading}\nТак слышно.\n\n[[undetermined:cadence]]",
        "Первое.\n\nВторое с [[bars:3]].\n\n{notes, knowledge}\n\n[[noComposer]]\n\n## Часть {knowledge}\nСлова.\n\n## Ещё {notes}\nСлова.",
        "Точка.\n## Без текста {knowledge}\n## Таблица {reading}\n\n| | Одно | Другое |\n| --- | --- | --- |\n| Аккорд | [[chord.2.1]] | [[key.1|ля минора]] |\n| Место | [[bars:2]] | |\nПосле.\n## Конец\nСлова\n{knowledge}",
        "Точка.\r\n\r\n## Таблица без краёв {reading}\r\nОдно | Другое\r\n--- | ---\r\n[[chord.2.1]] | тихо\r\n\r\n## Ещё\r\nСлова.\r\n",
        "## Ответ\nОдно слово.\n\n## Почему {reading}\nВторое.\n\nТретье.\n\n## Конец {knowledge}\nСлова.",
        "## Сразу часть {reading}\nПервое.\n\nВторое.\n\n## Конец\nСлова.",
        "Точка.\n\n**Жирный заголовок** {knowledge}\nСлова.\n\n**Второй:**\nСлова (ноты).\n(ноты)\n\nКонец.",
        "Точка.\n\n## [[no.such]]\n\n## Настоящая {notes}\nСлова.\n\n##\nДальше.\n\n## {knowledge}\nЕщё.",
        "Точка.\n\n## Слабее к концу {notes}\nЕсть [[chord.2.1]].\n\nДлинное продолжение.\n\n{knowledge}\n\n## Место\nВ [[bars:2]].\n[[noComposer]]\n\n## Снова\nВ [[bars:2]].",
        "[[offSubject]]\nЯ о музыке.\n\n## И всё же {reading}\nСлова.\n",
        "Нет частей.\n\nСовсем нет, [[bars:2]].\n\n- пункт\n- другой\n\n{knowledge}",
        "| a | b |\n|---|---|\n| 1 | 2 |\n\n## Часть\nСлова.\n\n---\n\n## Часть\nСлова.\n",
        "[[offSubject]]",
        "## Ответ\nСлово.\n\n## [[chord.9.9]]\n",
        "## Ответ\nСлово.\n\n## [[chord.9.9]]\nЕщё слово.\n\n## Часть {knowledge}\nСлова.\n\n## [[a.b]] {notes}\nИ ещё.\n\n## Конец\nСлова.",
        "Точка.\n\n## [[a.b]]\n## [[c.d]]\n",
        "## Прочтение\nЗдесь темно.\n\n## Общие знания\nТак писал Шопен.\n\n## Ещё\nСлова.",
        "Точка.\n\n- Из нот\n- - пункт\n- # знак\n- > цитата\n\n## Раз\nСлова.\n\n- (ноты)\n\n## Два\nСлова.\n\n## Три\nСлова.",
        "Точка.\n\n## [[a.b]]\n## [[c.d]]\nСлова.\n\n{knowledge}\n\n## [[e.f]]\n\n##\n> цитата\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n## Конец\nСлова.",
    ];

    [Theory]
    [MemberData(nameof(Texts))]
    public void What_is_shown_never_changes_wherever_the_text_is_cut(string text) => Grows(text, s_context, []);

    /// <summary>What the app did it says itself, in a line of its own: the mark for it changes nothing of what is shown.</summary>
    [Theory]
    [InlineData("[[done]]\n\nТемно из-за [[chord.2.1]].\n\n## Раз {notes}\nСлова.\n\n## Два\nСлова.")]
    [InlineData("[[done]]\nГотово.\n\n## Раз {reading}\nСлова.\n\n## Два\nСлова.")]
    [InlineData("Точка.\n\n## Раз {reading}\nСлова.\n\n[[done]]\n\n## Два\nСлова.\n[[done]]")]
    [InlineData("[[done]]\nГотово, играю.\n\n{plain}")]
    [InlineData("[[done]]")]
    public void An_answer_beside_an_action_grows_to_itself(string text) => Grows(text, s_context, [s_acted]);

    [Fact]
    public void An_action_done_after_something_was_shown_is_marked_at_the_end()
    {
        var first = new AnswerAsWritten(s_context, [], Words.Russian);
        AssistantAnswer shown = first.Add("Точка.\n\n## Раз {reading}\nСлова.\n\n## Не показано\n")!.Answer;

        var second = new AnswerAsWritten(s_context, [.. Told(first), TurnEntry.Resulted([s_acted])], Words.Russian);
        AssistantAnswer grown = second.Add("[[done]]\n\n## Два {reading}\nСлова.\n\n## Три\n")!.Answer;
        Continues(shown, grown, "Два");
        Assert.False(grown.Done);
        Assert.True(second.Whole()!.Answer.Done);
    }

    [Fact]
    public void Each_board_of_the_answer_grows_to_itself()
    {
        JsonNode file = JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", "assistant-answers.json")))!;
        foreach (JsonObject example in file["cases"]!.AsArray().OfType<JsonObject>())
        {
            ToolOutcome[] results = [.. example["results"]!.AsArray().Select(static result => new ToolOutcome(result!["id"]!.GetValue<string>(), result["name"]!.GetValue<string>(), JsonSerializer.SerializeToElement(result["content"])))];
            string model = example["model"]!.GetValue<string>();
            JsonElement context = JsonSerializer.SerializeToElement(example["context"]);
            Grows(model, context, results);

            // Nothing of an answer like these waits for its end but the last part.
            var answer = new AnswerAsWritten(context, [TurnEntry.Resulted(results)], Words.Russian);
            int parts = answer.Add(model + "\n")?.Answer.Parts.Count ?? -1;
            Assert.Equal(answer.Whole()!.Answer.Parts.Count - 1, parts);
        }
    }

    [Fact]
    public void A_part_is_ready_once_the_next_heading_stands_and_the_first_paragraph_with_the_first()
    {
        var answer = new AnswerAsWritten(s_context, [], Words.Russian);
        Assert.Null(answer.Add("Темно из-за [[chord"));
        Assert.Null(answer.Add(".2.1]].\n\n"));
        Assert.Null(answer.Add("## Что здесь {no"));
        Assert.Null(answer.Shown);
        Assert.Equal(("Темно из-за [Am → chord.2.1].", ""), Said(answer.Add("tes}\nЕсть")));
        Assert.NotNull(answer.Shown);

        // Its mark may still come: {knowledge} on the part's last line would be its source.
        Assert.Null(answer.Add(" [[chord.2.1]].\n\n"));
        Assert.Null(answer.Add("{knowledge}\n\n## Поч"));
        Assert.Equal(("Темно из-за [Am → chord.2.1].", "Что здесь: Knowledge"), Said(answer.Add("ему\nТак")));
        Assert.Null(answer.Add(" слышно.\n\nИ ещё."));
        Assert.Equal(("Темно из-за [Am → chord.2.1].", "Что здесь: Knowledge, Почему: Reading"), Said(answer.Whole()));
    }

    [Fact]
    public void What_would_not_read_back_the_same_after_a_tool_waits_for_the_whole_answer()
    {
        var answer = new AnswerAsWritten(s_context, [], Words.Russian);
        Assert.Null(answer.Add("Точка.\n\n- Из нот\n\n## Раз\nСлова.\n\n## Два\n"));
        Assert.Null(answer.Shown);
        Assert.Equal(2, answer.Whole()!.Answer.Parts.Count);

        // An opening shown without its parts does not say of itself that it states nothing of the music.
        var opening = new AnswerAsWritten(s_context, [], Words.Russian);
        opening.Add("Точка.\n\n## Раз\n");
        Assert.Equal("Точка.", opening.Shown);
    }

    [Theory]
    [InlineData("Чьё это, не знаю.\n[[noComposer]]\n\n## Раз\nСлова.\n", true)]
    [InlineData("Чьё это, не знаю.\n\n## Раз\nСлова.\n[[noComposer]]\n\n## Два\nСлова.\n", false)]
    public void The_line_about_the_composer_stands_above_the_parts_so_named_among_them_it_waits_for_the_end(string text, bool shown)
    {
        var answer = new AnswerAsWritten(s_context, [], Words.Russian);
        Assert.Equal(shown, answer.Add(text)!.Answer.NoComposer);
        Assert.True(answer.Whole()!.Answer.NoComposer);
    }

    [Fact]
    public void An_answer_that_breaks_off_keeps_what_had_ended_and_nothing_half_written()
    {
        var none = new AnswerAsWritten(s_context, [], Words.Russian);
        none.Add("Темно из-за");
        Assert.Null(none.BrokenOff());

        var paragraphs = new AnswerAsWritten(s_context, [], Words.Russian);
        Assert.Null(paragraphs.Add("Первое.\n\nВторое из-за [[cho"));
        Assert.Equal("Первое.\n\n{reading}", paragraphs.BrokenOff()!.Text);

        var parts = new AnswerAsWritten(s_context, [], Words.Russian);
        parts.Add("Темно.\n\n## Раз {knowledge}\nСлова.\n\n## Два {notes}\nПолсло");
        Assert.Equal("Темно.\n\n## Раз {knowledge}\nСлова.", parts.BrokenOff()!.Text);
    }

    [Fact]
    public void An_answer_goes_on_from_what_was_shown_before_a_tool()
    {
        var first = new AnswerAsWritten(s_context, [], Words.Russian);
        AssistantAnswer shown = first.Add("Темно.\n\n## Раз {knowledge}\nСлова.\n\n## Не показано {reading}\nСлова.\n")!.Answer;
        Assert.Equal("Темно.\n\n## Раз {knowledge}\nСлова.", first.Shown);

        // What stands before the first heading now is a part of its own: the one above it no longer grows.
        var second = new AnswerAsWritten(s_context, Told(first), Words.Russian);
        Assert.Null(second.Add("И ещё.\n\n{knowledge}\n[[noComposer]]\n\n"));
        AssistantAnswer grown = second.Add("## Три\n")!.Answer;
        Continues(shown, grown, "Три");
        Assert.Equal(["Раз", ""], grown.Parts.Select(static part => part.Title));
        Assert.False(grown.NoComposer);
        Assert.Equal("И ещё.\n\n{knowledge}", second.Shown);

        // Each turn's words go back once, beside its own calls.
        var third = new AnswerAsWritten(s_context, [.. Told(first), .. Told(second)], Words.Russian);
        Assert.Null(third.Shown);
        third.Add("## Четыре\nСлова.\n[[noComposer]]");
        AssistantAnswer whole = third.Whole()!.Answer;
        Continues(grown, whole, "Четыре");
        Assert.Equal(["Раз", "", "Четыре"], whole.Parts.Select(static part => part.Title));
        Assert.True(whole.NoComposer);
    }

    [Fact]
    public void Nothing_a_tool_told_later_changes_what_was_shown_before_it()
    {
        ToolOutcome drafted = Drafted("c1", 2), again = Drafted("c2", 5);
        ToolOutcome chord = new("c3", "facts.get", Json("""
            {"ok": true, "ids": ["chord.3.1", "chord.2.1"], "items": [
              {"id": "chord.3.1", "kind": "chord", "certainty": "inferred", "text": "E, такт 3", "shows": "E", "bars": {"from": 3, "to": 3}},
              {"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "Другое", "shows": "Dm", "bars": {"from": 2, "to": 2}}]}
            """));
        var first = new AnswerAsWritten(s_context, [TurnEntry.Resulted([drafted])], Words.Russian);
        AssistantAnswer shown = first.Add("Темно.\n\n## Аккорд\nВ [[bars:3]] неясно.\n[[undetermined:chord]]\n\n## Из нот {notes}\nЕсть [[chord.2.1]].\n[[compare]]\n\n## Дальше\n")!.Answer;
        Assert.Equal("chord", shown.Parts[0].Undetermined);
        Assert.Equal("c1", shown.Parts[1].Actions[^1].Draft!.Call);

        var second = new AnswerAsWritten(s_context, [TurnEntry.Resulted([drafted]), TurnEntry.Called([], first.Shown), TurnEntry.Resulted([chord, again])], Words.Russian);
        second.Add("## Теперь ясно {notes}\nЭто [[chord.3.1]], не [[chord.2.1|прежний]].\n[[compare]]");

        AssistantAnswer whole = second.Whole()!.Answer;
        Continues(shown, whole, "Теперь");
        Assert.Equal((AnswerSource.Notes, "c2"), (whole.Parts[^1].Source, whole.Parts[^1].Actions[^1].Draft!.Call));
        Assert.Equal(["Am, такт 2, доля 1", "E, такт 3"], whole.Facts.Select(static fact => fact.GetProperty("text").GetString()));
    }

    /// <summary>The entry of a turn that showed something and then called a tool.</summary>
    private static TurnEntry[] Told(AnswerAsWritten answer) => [TurnEntry.Called([], answer.Shown)];

    private static JsonElement Json(string json) => JsonSerializer.Deserialize<JsonElement>(json);

    private static readonly ToolOutcome s_acted = new("c1", "app.play", Json("""{"tool": "app.play", "kind": "act", "ok": true}"""));

    private static ToolOutcome Drafted(string call, int bar) =>
        new(call, "variation.make", Json($$"""{"ok": true, "drafts": [{"edits": [{"before": {"bar": {{bar}} }, "after": {"bar": {{bar}} } }] }] }"""));

    /// <summary>The first paragraph and each part with its source.</summary>
    private static (string Lead, string Parts) Said(CheckedAnswer? ready) =>
        (Line(ready!.Answer.Lead), string.Join(", ", ready.Answer.Parts.Select(static part => $"{part.Title}: {part.Source}")));

    private static void Grows(string text, JsonElement context, ToolOutcome[] results)
    {
        CheckedAnswer whole = AnswerCheck.Check(text, context, results, Words.Russian)!;
        var answer = new AnswerAsWritten(context, [TurnEntry.Resulted(results)], Words.Russian);
        AssistantAnswer shown = new();
        for (int index = 0; index < text.Length; index++)
        {
            if (answer.Add(text[index].ToString()) is { } ready)
            {
                Continues(shown, ready.Answer, text[..(index + 1)]);
                Continues(ready.Answer, whole.Answer, text[..(index + 1)]);

                // Should the model call a tool here, the next turn begins with the same.
                AssistantAnswer after = new AnswerAsWritten(context, [TurnEntry.Resulted(results), .. Told(answer)], Words.Russian).Whole()!.Answer;
                Continues(ready.Answer, after, text[..(index + 1)]);
                Continues(after, ready.Answer, text[..(index + 1)]);
                shown = ready.Answer;
            }

            if (answer.BrokenOff() is { Answer.OffSubject: false } broken)
            {
                Continues(shown, broken.Answer, text[..(index + 1)]);
            }
        }

        Assert.Equal(whole.Text, answer.Whole()!.Text);
        Continues(answer.Whole()!.Answer, whole.Answer, text);
        Continues(whole.Answer, answer.Whole()!.Answer, text);
    }

    /// <summary><paramref name="later"/> holds everything of <paramref name="shown"/> at its place, as it was, and what it adds stands below.</summary>
    private static void Continues(AssistantAnswer shown, AssistantAnswer later, string written)
    {
        (string? lead, string[] more, string line, string[] parts) = Json(shown);
        if (lead is not null || more.Length + parts.Length > 0)
        {
            Assert.Equal((written, lead), (written, Json(later).Lead));
        }

        Assert.Equal(more, Json(later).More.Take(more.Length));
        Assert.Equal(parts, Json(later).Parts.Take(parts.Length));
        if (lead is not null || more.Length > 0)
        {
            Assert.Equal((written, more.Length, line), (written, later.More.Count, Json(later).Line));
        }
    }

    /// <summary>What the app draws of the answer, piece by piece; the line under the opening is its sources.</summary>
    private static (string? Lead, string[] More, string Line, string[] Parts) Json(AssistantAnswer answer)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            answer.Write(json);
        }

        JsonElement written = JsonDocument.Parse(buffer.ToArray()).RootElement;
        string[] Raw(string name) => [.. written.GetProperty(name).EnumerateArray().Select(static item => item.GetRawText())];
        return (answer.Lead.Count == 0 ? null : written.GetProperty("lead").GetRawText(), Raw("more"), string.Join(" ", Raw("sources")), Raw("parts"));
    }
}