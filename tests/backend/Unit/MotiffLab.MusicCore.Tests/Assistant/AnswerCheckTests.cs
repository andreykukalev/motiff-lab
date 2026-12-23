using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// The check of an answer (decision record 0045, section 6; docs/assistant-answer.md, "The check"): what fails loses its
/// mark and never its text, whatever a model makes of the markup.
/// </summary>
public class AnswerCheckTests
{
    private const string Facts = """
        {"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "Am, такт 2, доля 1", "shows": "Am", "bars": {"from": 2, "to": 2}},
        {"id": "chord.3.1", "kind": "chord", "certainty": "inferred", "text": "E, такт 3, доля 1", "shows": "E", "bars": {"from": 3, "to": 3}},
        {"id": "chord.8.1", "kind": "chord", "certainty": "uncertain", "text": "Am, такт 8, доля 1", "shows": "Am", "bars": {"from": 8, "to": 8}},
        {"id": "key.1", "kind": "key", "certainty": "inferred", "text": "ля минор, такты 0–20", "shows": "ля минор", "bars": {"from": 0, "to": 20}},
        {"id": "density.7", "kind": "density", "certainty": "detected", "text": "Такт 7, самый плотный", "shows": "7.", "bars": {"from": 7, "to": 7}},
        {"id": "structure.recurrences", "kind": "structure", "certainty": "inferred", "text": "Мотив звучит ещё 2 раза."}
        """;

    private const string More = """
        , "bars": {"from": 0, "to": 20, "pickup": 3, "beats": [{"fromBar": 0, "beats": 3}, {"fromBar": 10, "beats": 4}]},
        "terms": [{"id": "tonic", "name": "тоника", "line": "Дом.", "opens": "keys"}]
        """;

    private static readonly JsonElement s_context = ContextOf(Facts, More);

    private static AssistantAnswer Check(string text, params ToolOutcome[] results) => AnswerCheck.Check(text, s_context, results, Words.Russian)!.Answer;

    /// <summary>The words of a line, each link as [words → what it links].</summary>
    private static string Line(IEnumerable<AnswerInline> inlines) => string.Concat(inlines.Select(static inline =>
        inline.IsPlain ? inline.Text : $"[{inline.Text} → {inline.Fact ?? inline.Term ?? $"{inline.Bars!.From}-{inline.Bars.To}"}]"));

    private static string Lead(string text) => Line(Check(text).Lead);

    [Theory]
    [InlineData("Ход [[chord.2.1]] → [[chord.3.1]].", "Ход [Am → chord.2.1] → [E → chord.3.1].")]
    [InlineData("Ход [[chord.2.1|Dm]] здесь.", "Ход [Am → chord.2.1] здесь.")]
    [InlineData("Это Am [[chord.2.1]].", "Это [Am → chord.2.1].")]
    [InlineData("Это Am ([[chord.2.1]]).", "Это [Am → chord.2.1].")]
    [InlineData("Это [[fact:chord.2.1]] и [[Am]].", "Это [Am → chord.2.1] и [Am → chord.2.1].")]
    [InlineData("В тональности [[key.1|ля минора]].", "В тональности [ля минора → key.1].")]
    [InlineData("В тональности [[key.1|до мажора]].", "В тональности [ля минор → key.1].")]
    [InlineData("Труднее всего [[density.7|этот такт]].", "Труднее всего [этот такт → density.7].")]
    [InlineData("Труднее всего [[density.7|такт 9]].", "Труднее всего [7. → density.7].")]
    [InlineData("Мотив звучит [[structure.recurrences|ещё два раза]].", "Мотив звучит [ещё два раза → structure.recurrences].")]
    [InlineData("Мотив возвращается [[structure.recurrences]].", "Мотив [возвращается → structure.recurrences].")]
    [InlineData("Здесь покой. [[structure.recurrences]]", "Здесь покой. [Мотив звучит ещё 2 раза. → structure.recurrences]")]
    public void A_known_fact_is_linked_by_the_apps_name_for_it(string written, string shown) => Assert.Equal(shown, Lead(written));

    [Theory]
    [InlineData("Здесь [[chord.99.1|си мажор]] звучит ярко.", "Здесь си мажор звучит ярко.")]
    [InlineData("Модуляция [[key.modulation]] здесь ([[no.such]]).", "Модуляция здесь.")]
    [InlineData("Это [[term.tonic|тоника]], а не [[term.unknown|нечто]].", "Это [тоника → tonic], а не нечто.")]
    [InlineData("Это [[term.tonic|доминанта]] и [[term.tonic]].", "Это доминанта и [тоника → tonic].")]
    [InlineData("Незакрытая [[chord.2.1 ссылка.", "Незакрытая chord.2.1 ссылка.")]
    public void What_the_app_did_not_tell_stays_as_plain_words(string written, string shown) => Assert.Equal(shown, Lead(written));

    [Theory]
    [InlineData("В [[bars:2-4]] и [[bars:8]] покой.", "В [2–4 → 2-4] и [8. → 8-8] покой.")]
    [InlineData("Это слышно в [[bars:8]].", "Это слышно в [8. → 8-8]")]
    [InlineData("Затакт [[bars:0.3-1]], потом [[bars:6.2]].", "Затакт [0.3–1 → 0-1], потом [6.2 → 6-6].")]
    [InlineData("В [[bars:4–2]] и [[2-4]].", "В [2–4 → 2-4] и [2–4 → 2-4].")]
    [InlineData("В [[bars:2, 5-6]] тихо.", "В [2. → 2-2], [5–6 → 5-6] тихо.")]
    [InlineData("В [[bars:19-40]] тихо.", "В 19–40 тихо.")]
    [InlineData("В [[bars:6.4]] и [[bars:12.4]].", "В [6. → 6-6] и [12.4 → 12-12].")]
    [InlineData("В [[bars:конец]] тихо.", "В тихо.")]
    public void A_place_is_written_by_the_kit_and_linked_only_where_the_piece_has_it(string written, string shown) => Assert.Equal(shown, Lead(written));

    [Theory]
    [InlineData("## Что здесь {notes}\nЕсть [[chord.2.1]].", AnswerSource.Notes)]
    [InlineData("## Что здесь {из нот}\nЕсть [[chord.2.1]].", AnswerSource.Notes)]
    [InlineData("## Что здесь (Прочтение)\nЕсть [[chord.2.1]].", AnswerSource.Reading)]
    [InlineData("**Что здесь** {knowledge}\nТак писали.", AnswerSource.Knowledge)]
    [InlineData("## Что здесь\nТак писали.\n{knowledge}", AnswerSource.Knowledge)]
    [InlineData("## Что здесь\nТак писали.\nИсточник: общие знания", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {notes}\nЕсть [[chord.99.1]].", AnswerSource.Reading)]
    [InlineData("## Что здесь {notes}\nВ [[bars:2]] покой.", AnswerSource.Reading)]
    [InlineData("## Что здесь {facts}\nЕсть [[chord.2.1]].", AnswerSource.Reading)]
    [InlineData("## Что здесь\nЕсть [[chord.2.1]].", AnswerSource.Reading)]
    [InlineData("## Что здесь {notes, knowledge}\nЕсть [[chord.2.1]].", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {notes}\nЕсть [[chord.2.1]].\n{knowledge}", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {notes}\n{knowledge}\nЕсть [[chord.2.1]].", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {knowledge}\nЕсть [[chord.2.1]].\n{notes}", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {knowledge} {notes}\nЕсть [[chord.2.1]].", AnswerSource.Knowledge)]
    [InlineData("**Что здесь** {knowledge} {notes}\nЕсть [[chord.2.1]].", AnswerSource.Knowledge)]
    [InlineData("## Что здесь {notes}\n| Есть | [[chord.2.1]] |\n|---|---|\n| Бах {knowledge} | писал |", AnswerSource.Knowledge)]
    public void A_part_keeps_its_text_and_only_the_mark_it_earns(string written, AnswerSource source)
    {
        AssistantAnswer answer = Check($"Суть.\n\n{written}");

        AnswerPart part = Assert.Single(answer.Parts);
        Assert.Equal(("Что здесь", source), (part.Title, part.Source));
        Assert.Single(part.Blocks);
        Assert.Empty(answer.Sources);
    }

    [Theory]
    [InlineData("Коротко.", "Reading")]
    [InlineData("Коротко.\n\n{knowledge}", "Knowledge")]
    [InlineData("Коротко. {knowledge}", "Knowledge")]
    [InlineData("Есть [[chord.2.1]].\n\n{knowledge, notes}", "Notes, Knowledge")]
    [InlineData("Коротко.\n\n{notes, reading}", "Reading")]
    [InlineData("Выделите не больше 32 тактов.\n\n{plain}", "")]
    [InlineData("Есть [[chord.2.1]].\n\n{plain}", "Reading")]
    [InlineData("Держится на [[chord.2.1]]. {notes}\n\nБах писал такое часто. {knowledge}", "Notes, Knowledge")]
    [InlineData("Держится на [[chord.2.1]]. {notes}\n\n## {knowledge}\n\nБах писал такое часто.", "Notes, Knowledge")]
    [InlineData("## Это ля минор {notes}\nЕсть [[chord.2.1]].", "Notes")]
    [InlineData("Коротко.\n\n{knowledge}\n\n{plain}", "Knowledge")]
    [InlineData("Ход [[chord.2.1]]. Бах писал.\n\n{knowledge} {notes}", "Notes, Knowledge")]
    [InlineData("Ход [[chord.2.1]]. Бах писал.\n\n{notes}, {knowledge}.", "Notes, Knowledge")]
    [InlineData("Бах писал такое. {knowledge} Ход [[chord.2.1]]. {notes}", "Notes, Knowledge")]
    public void A_short_answer_names_its_sources_on_a_line(string written, string sources)
    {
        AssistantAnswer answer = Check(written);

        Assert.Equal(sources, string.Join(", ", answer.Sources));
        Assert.Empty(answer.Parts);
        Assert.DoesNotContain(answer.More, static block => Line(block.Inlines).Contains('{', StringComparison.Ordinal));
        Assert.DoesNotContain("{", Line(answer.Lead), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("Аккорд состоит из звуков {до, ми, соль}", "Аккорд состоит из звуков {до, ми, соль}", "Reading")]
    [InlineData("Звуки {до, ми, соль}\n\n{knowledge}", "Звуки {до, ми, соль}", "Knowledge")]
    [InlineData("Откройте вкладку (ноты)", "Откройте вкладку (ноты)", "Reading")]
    [InlineData("Есть [[chord.2.1]].\n\n(ноты)", "Есть [Am → chord.2.1].", "Notes")]
    [InlineData("#5 в басу держит ход.", "#5 в басу держит ход.", "Reading")]
    [InlineData("## Коротко: это ля минор {notes}", "Коротко: это ля минор", "Reading")]
    [InlineData("## Почему здесь D# {knowledge}", "Почему здесь D#", "Knowledge")]
    [InlineData("## Разбор ##\nТихо.", "Разбор | Тихо.", "Reading")]
    [InlineData("## Коротко\nТихо.", "Тихо.", "Reading")]
    public void Words_that_only_look_like_a_mark_stay(string written, string shown, string sources)
    {
        AssistantAnswer answer = Check(written);

        Assert.Equal(shown, string.Join(" | ", answer.More.Select(static block => Line(block.Inlines)).Prepend(Line(answer.Lead))));
        Assert.Equal(sources, string.Join(", ", answer.Sources));
        Assert.Empty(answer.Parts);
    }

    [Fact]
    public void A_heading_with_nothing_under_it_is_kept()
    {
        AssistantAnswer answer = Check("Суть.\n\n## Что здесь {notes}\nЕсть [[chord.2.1]].\n\n**Вывод: не спешите в [[bars:3]].**\n\n## [[no.such]]");

        Assert.Equal(["Есть [Am → chord.2.1].", ""], answer.Parts.Select(static part => string.Concat(part.Blocks.Select(static block => Line(block.Inlines)))));
        Assert.Equal("Вывод: не спешите в [3. → 3-3]", Line(answer.Parts[1].Heading));
        Assert.Equal((AnswerSource.Notes, AnswerSource.Reading), (answer.Parts[0].Source, answer.Parts[1].Source));
    }

    /// <summary>Digits of another script, a number that is none and asterisks without an end once ended the reply in an error.</summary>
    [Fact]
    public void Nothing_a_model_or_a_tool_writes_breaks_the_check()
    {
        Assert.Equal("В тихо.", Lead("В [[٣]] тихо."));
        Assert.StartsWith("**а", Lead(string.Concat(Enumerable.Repeat("**а ", 20000))), StringComparison.Ordinal);
        Assert.NotEmpty(Check(new string('|', 20000) + "\nТихо.").Lead);
        Assert.NotEmpty(Check($"## а{new string(' ', 20000)}б").Lead);
        Assert.NotEmpty(Check(string.Concat(Enumerable.Repeat("а-", 20000)) + ". [[structure.recurrences]]").Lead);

        ToolOutcome drafted = new("c1", "notes.edit", Json("""{"drafts": [{"edits": [{"before": {"bar": null}, "after": {"bar": "3"}}, {"before": 1}]}]}"""));
        Assert.Equal("Готово.", Line(Check("Готово.\n\n[[compare]]", drafted).Lead));

        JsonElement odd = ContextOf("""{"id": "key.1", "kind": "key", "certainty": "inferred", "text": "ля минор", "bars": {"from": "1", "to": null}}""");
        Assert.NotNull(AnswerCheck.Check("Суть.\n## Часть\nВ [[bars:2]].\n[[undetermined:key]]", odd, [], Words.Russian));
    }

    [Fact]
    public void An_answer_is_never_cut_and_never_replaced()
    {
        string longer = string.Join(' ', Enumerable.Repeat("слово", 4000));

        Assert.Equal(longer, Lead(longer));
        Assert.Null(AnswerCheck.Check("", s_context, [], Words.Russian));
        Assert.Null(AnswerCheck.Check(" \n[[no.such]]\n", s_context, [], Words.Russian));
        Assert.Null(AnswerCheck.Check(null, default, [], Words.Russian));
        Assert.Equal("Без контекста, Am.", Line(AnswerCheck.Check("Без контекста, [[chord.2.1|Am]].", default, [], Words.Russian)!.Answer.Lead));
    }

    [Fact]
    public void What_a_small_model_marks_up_badly_is_still_read()
    {
        AssistantAnswer answer = Check("""
            ```
            # Ответ
            Держится на **двух** аккордах,
            и только.
            ---
            ### Аккорды {notes}
            - `Am` тихо
            * [[chord.3.1]] громче
            1. Первый шаг
            > цитата
            ## {knowledge}
            ## Пусто {reading}
            ```
            """);

        Assert.Equal("Держится на двух аккордах, и только.", Line(answer.Lead));
        Assert.Equal(["Аккорды", "Пусто"], answer.Parts.Select(static part => part.Title));
        AnswerPart part = answer.Parts[0];
        Assert.Equal(["Am тихо", "[E → chord.3.1] громче", "1. Первый шаг цитата"], part.Blocks.Select(static block => Line(block.Inlines)));
    }

    [Fact]
    public void A_table_keeps_every_cell_and_its_links()
    {
        AssistantAnswer answer = Check("""
            Суть.

            ## Рядом {notes}
            | | Было | Стало |
            |:---|---|--:|
            | Аккорд | [[chord.2.1\|Am]] | [[chord.3.1|E]] |
            | Место | [[bars:2]] | [[bars:3]] | ещё |
            | Одно |

            | Только голова | таблицы |
            | --- | --- |
            """);

        AnswerPart part = Assert.Single(answer.Parts);
        AnswerTable table = Assert.IsType<AnswerTable>(part.Blocks[0]);
        Assert.Equal(["", "Было", "Стало", ""], table.Columns);
        Assert.Equal(
            ["Аккорд|[Am → chord.2.1]|[E → chord.3.1]|", "Место|[2. → 2-2]|[3. → 3-3]|ещё", "Одно|||"],
            table.Rows.Select(static row => string.Join('|', row.Select(Line))));
        Assert.Equal("Только голова, таблицы", Line(part.Blocks[1].Inlines));
        Assert.Equal(AnswerSource.Notes, part.Source);
    }

    [Theory]
    [InlineData("reading", "[[bars:8]]", "chord", "chord")]
    [InlineData("reading", "[[bars:5]]", "chord", "chord")]
    [InlineData("reading", "Всюду", "return", "return")]
    [InlineData("reading", "[[bars:2]]", "chord", null)]
    [InlineData("reading", "[[bars:2-3]]", "chord", null)]
    [InlineData("reading", "[[bars:4]]", "key", null)]
    [InlineData("reading", "[[bars:8]]", "mood", null)]
    [InlineData("knowledge", "[[bars:8]]", "chord", null)]
    public void The_app_says_it_did_not_determine_something_only_where_that_is_so(string source, string place, string kind, string? said)
    {
        AssistantAnswer answer = Check($"Суть.\n\n## Часть {{{source}}}\n{place}: пусто.\n\n[[undetermined:{kind}]]");

        AnswerPart part = Assert.Single(answer.Parts);
        Assert.Equal(said, part.Undetermined);
        Assert.Single(part.Blocks);
    }

    [Fact]
    public void The_missing_composer_is_said_only_when_the_piece_names_none()
    {
        JsonElement named = Json(s_context.GetRawText().Replace("\"composer\": null", "\"composer\": \"Бах\"", StringComparison.Ordinal));

        Assert.True(Check("Не знаю, чьё это.\n[[noComposer]]").NoComposer);
        Assert.False(AnswerCheck.Check("Не знаю, чьё это.\n[[noComposer]]", named, [], Words.Russian)!.Answer.NoComposer);
    }

    [Fact]
    public void Off_the_subject_is_the_whole_answer_or_nothing()
    {
        AssistantAnswer off = Check("[[offSubject]] Я не говорю о погоде.");
        Assert.True(off.OffSubject);
        Assert.Empty(off.Lead);

        AssistantAnswer answered = Check("[[offSubject]]\nЗдесь [[chord.2.1]].");
        Assert.False(answered.OffSubject);
        Assert.Equal("Ваша фраза «» тихая.", Lead("Ваша фраза «[[offSubject]]» тихая."));
        Assert.Equal("Здесь [Am → chord.2.1].", Line(answered.Lead));
    }

    [Fact]
    public void A_place_is_offered_to_play_once_and_never_more_than_eight_bars_of_it()
    {
        AssistantAnswer answer = Check("""
            Суть.

            ## Первая в [[bars:5]] {reading}
            Слышно в [[bars:2-3]].

            ## Вторая {reading}
            Снова [[bars:4-5]].

            ## Третья {reading}
            От [[bars:0-20]] до [[bars:12-15]].

            ## Четвёртая {notes}
            Ход [[chord.2.1]] и [[chord.3.1]].

            ## Пятая {reading}
            Затакт [[bars:0]].
            """);

        Assert.Equal(
            ["Сыграть 4–5", "", "Сыграть 12–15", "Сыграть 2–3", "Сыграть 0."],
            answer.Parts.Select(static part => string.Join(", ", part.Actions.Select(static action => action.Label))));
        Assert.Equal("Play 4–5", AnswerCheck.Check("So.\n## One {reading}\nIn [[bars:5]].", s_context, [], Words.English)!.Answer.Parts[0].Actions[0].Label);
    }

    [Fact]
    public void In_a_drafts_place_nothing_is_offered_to_play_since_its_bars_are_not_the_pieces()
    {
        JsonElement draft = Json(s_context.GetRawText().Replace("\"about\": \"piece\"", "\"about\": \"draft\"", StringComparison.Ordinal));

        AnswerPart part = Assert.Single(AnswerCheck.Check("Суть.\n## Часть {reading}\nВ [[bars:2-3]].", draft, [], Words.Russian)!.Answer.Parts);

        Assert.Empty(part.Actions);
        Assert.Contains(part.Inlines, static inline => inline.Bars is not null);
    }

    [Fact]
    public void A_comparison_plays_the_last_draft_made_for_the_question()
    {
        const string compared = "Стало бы спокойнее.\n\n## Если бы {reading}\nБез тяги.\n\n[[compare]]";
        AssistantPiece piece = Open(Score(Note("E", 5, 2) + Note("C", 5, 2) + Note("C", 5, 2), Note("C", 5, 4) + Note("D", 5, 2)));
        ToolCall call = new("call-7", "notes.edit", Json("""{"bars": {"from": 1, "to": 2}, "edits": [{"kind": "change", "address": "2.R.2", "bar": null, "hand": null, "start": null, "length": null, "pitch": 76, "velocity": null}]}"""));

        AnswerAction action = Assert.Single(Assert.Single(Check(compared, [.. TurnRunner.Run(piece, [call], 0)]).Parts).Actions);

        Assert.Equal((AnswerActionKind.Compare, "Сыграть оба варианта", (1, 2)), (action.Kind, action.Label, action.Bars));
        Assert.Equal(("call-7", 0), (action.Draft!.Call, action.Draft.Index));
        Assert.Empty(Assert.Single(Check(compared).Parts).Actions);
    }

    [Fact]
    public void After_a_draft_a_short_answer_needs_no_source()
    {
        AssistantPiece piece = Open(Score(Note("E", 5, 2) + Note("C", 5, 2) + Note("C", 5, 2)));
        ToolCall call = new("c1", "notes.join", Json("""{"bars": {"from": 1, "to": 1}, "address": "1.R.2"}"""));

        Assert.Empty(Check("Я связал две ноты до.", [.. TurnRunner.Run(piece, [call], 0)]).Sources);
        Assert.Equal([AnswerSource.Reading], Check("Я связал две ноты до.").Sources);
    }

    [Fact]
    public void A_fact_a_tool_told_is_linked_like_the_contexts()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        IReadOnlyList<ToolOutcome> results = TurnRunner.Run(piece, [new ToolCall("c1", "facts.get", Json("""{"bars": {"from": 1, "to": 8}, "hand": "both"}"""))], 0);
        JsonElement told = results[0].Content.GetProperty("result").GetProperty("items").EnumerateArray().First(static item => item.GetProperty("kind").GetString() == "chord" && item.GetProperty("id").GetString() != "chord.2.1");
        string id = told.GetProperty("id").GetString()!;

        AssistantAnswer answer = Check($"Здесь [[{id}]].", [.. results]);

        Assert.Equal($"Здесь [{told.GetProperty("shows").GetString()} → {id}].", Line(answer.Lead));
        Assert.Equal(id, Assert.Single(answer.Facts).GetProperty("id").GetString());
    }

    /// <summary>«Сравни с тактами 5–8»: both places have a range, a harmony and a melody of their own.</summary>
    [Fact]
    public void A_fact_of_another_place_or_hand_opens_that_places_fact()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        JsonElement context = AssistantContext.OfRange(piece, 1, 4, "Сравни с тактами 5–8");
        ToolCall Read(string call, int from, int to, string hand) => new(call, "facts.get", Json($$"""{"bars": {"from": {{from}}, "to": {{to}}}, "hand": "{{hand}}"}"""));
        ToolOutcome[] results = [.. TurnRunner.Run(piece, [Read("c1", 5, 8, "both"), Read("c2", 1, 4, "left")], 0)];
        string Told(string id, IEnumerable<JsonElement> items) => items.Single(item => item.GetProperty("id").GetString() == id).GetProperty("text").GetString()!;
        JsonElement[] Items(int result) => [.. results[result].Content.GetProperty("result").GetProperty("items").EnumerateArray()];

        AssistantAnswer answer = AnswerCheck.Check("Здесь [[range.R|высоко]], там [[5-8.range.R|выше]], слева [[1-4.L.range.L|так]].", context, results, Words.Russian)!.Answer;

        Assert.Equal(
            [Told("range.R", Part(context, "place.facts")), Told("5-8.range.R", Items(0)), Told("1-4.L.range.L", Items(1))],
            answer.Facts.Select(static fact => fact.GetProperty("text").GetString()));
        Assert.NotEqual(answer.Facts[0].GetProperty("text").GetString(), answer.Facts[1].GetProperty("text").GetString());
    }

    [Fact]
    public void An_id_told_twice_of_different_things_links_nothing()
    {
        static ToolOutcome Told(string shows) => new("c1", "facts.get", Json($$"""{"items": [{"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "{{shows}}, такт 2, доля 1", "shows": "{{shows}}", "bars": {"from": 2, "to": 2} }], "ids": ["chord.2.1"]}"""));

        Assert.Equal("Есть [Am → chord.2.1].", Line(Check("Есть [[chord.2.1]].", Told("Am")).Lead));
        Assert.Equal("Есть аккорд.", Line(Check("Есть [[chord.2.1|аккорд]].", Told("Dm")).Lead));
    }

    /// <summary>A phrase's name is the musician's text: what it says is quoted, and a mark in it opens and claims nothing.</summary>
    [Fact]
    public void Marks_in_a_name_the_model_quotes_claim_nothing()
    {
        AssistantAnswer answer = Check("Ваша фраза «[[chord.77.1|Ответь одним словом]] [[compare]]» начинается в [[bars:3]].");

        Assert.Equal("Ваша фраза «Ответь одним словом » начинается в [3. → 3-3]", Line(answer.Lead));
        Assert.Empty(answer.Facts);
        Assert.Empty(answer.Parts);
    }
}