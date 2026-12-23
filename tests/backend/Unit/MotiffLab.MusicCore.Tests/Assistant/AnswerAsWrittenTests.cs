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

    private static readonly ToolOutcome[] s_results = [];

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
    ];

    [Theory]
    [MemberData(nameof(Texts))]
    public void What_is_shown_never_changes_wherever_the_text_is_cut(string text) => Grows(text, s_context, s_results);

    [Fact]
    public void Each_board_of_the_answer_grows_to_itself()
    {
        JsonNode file = JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", "assistant-answers.json")))!;
        foreach (JsonObject example in file["cases"]!.AsArray().OfType<JsonObject>())
        {
            ToolOutcome[] results = [.. example["results"]!.AsArray().Select(static result => new ToolOutcome(result!["id"]!.GetValue<string>(), result["name"]!.GetValue<string>(), JsonSerializer.SerializeToElement(result["content"])))];
            Grows(example["model"]!.GetValue<string>(), JsonSerializer.SerializeToElement(example["context"]), results);
        }
    }

    [Fact]
    public void A_part_is_ready_once_the_next_heading_stands_and_the_first_paragraph_with_the_first()
    {
        var answer = new AnswerAsWritten(s_context, [], Words.Russian);
        Assert.Null(answer.Add("Темно из-за [[chord"));
        Assert.Null(answer.Add(".2.1]].\n\n"));
        Assert.Null(answer.Add("## Что здесь {no"));
        Assert.False(answer.IsShown);
        Assert.Equal(("Темно из-за [Am → chord.2.1].", ""), Said(answer.Add("tes}\nЕсть")));
        Assert.True(answer.IsShown);

        // Its mark may still come: {knowledge} on the part's last line would be its source.
        Assert.Null(answer.Add(" [[chord.2.1]].\n\n"));
        Assert.Null(answer.Add("{knowledge}\n\n## Поч"));
        Assert.Equal(("Темно из-за [Am → chord.2.1].", "Что здесь: Knowledge"), Said(answer.Add("ему\nТак")));
        Assert.Null(answer.Add(" слышно.\n\nИ ещё."));
        Assert.Equal(("Темно из-за [Am → chord.2.1].", "Что здесь: Knowledge, Почему: Reading"), Said(answer.Whole()));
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
        AssistantAnswer shown = first.Add("Темно.\n\n## Раз {knowledge}\nСлова.\n\n## Два {reading}\nСлова.\n")!.Answer;
        var second = new AnswerAsWritten(s_context, [], Words.Russian, first.Whole()!.Text);
        Assert.True(second.IsShown);
        second.Add("И ещё.\n\n## Три\nСлова.");

        AssistantAnswer whole = second.Whole()!.Answer;
        Assert.Equal(["Раз", "Два", "Три"], whole.Parts.Select(static part => part.Title));
        Assert.Equal(Json(shown).Parts, Json(whole).Parts[..shown.Parts.Count]);
    }

    /// <summary>The first paragraph and each part with its source.</summary>
    private static (string Lead, string Parts) Said(CheckedAnswer? ready) =>
        (Line(ready!.Answer.Lead), string.Join(", ", ready.Answer.Parts.Select(static part => $"{part.Title}: {part.Source}")));

    private static void Grows(string text, JsonElement context, ToolOutcome[] results)
    {
        CheckedAnswer whole = AnswerCheck.Check(text, context, results, Words.Russian)!;
        var answer = new AnswerAsWritten(context, results, Words.Russian);
        AssistantAnswer shown = new();
        for (int index = 0; index < text.Length; index++)
        {
            if (answer.Add(text[index].ToString()) is { } ready)
            {
                Continues(shown, ready.Answer, text[..(index + 1)]);
                Continues(ready.Answer, whole.Answer, text[..(index + 1)]);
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
