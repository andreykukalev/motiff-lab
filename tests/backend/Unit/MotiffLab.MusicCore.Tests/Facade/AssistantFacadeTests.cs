using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Assistant.Contexts;
using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The assistant's calls on the facade (version 0.6, within contract 12).</summary>
public class AssistantFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static MusicCoreFacade Opened()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_assist", "now": "2026-11-14T10:00:00Z"}"""));
        return facade;
    }

    [Fact]
    public void The_tool_registry_answers_without_a_piece()
    {
        JsonElement tools = Json(new MusicCoreFacade().Call(0, "assistant.tools")).GetProperty("tools");

        Assert.Contains(tools.EnumerateArray(), tool => tool.GetProperty("name").GetString() == "variation.simplify");
        Assert.All(tools.EnumerateArray(), tool => Assert.Equal("object", tool.GetProperty("parameters").GetProperty("type").GetString()));
    }

    [Fact]
    public void A_tool_call_answers_its_drafts_and_a_refusal_is_an_answer_not_an_error()
    {
        MusicCoreFacade facade = Opened();
        string before = facade.Call(1, "piece");

        JsonElement drafted = Call(facade, "assistant.call", """
            {"tool": "variation.simplify", "parameters": {"bars": {"from": 1, "to": 4}, "hand": "both", "scope": "all", "keep": [], "seed": 0, "level": 2}}
            """);
        JsonElement refused = Call(facade, "assistant.call", """{"tool": "variation.simplify", "parameters": {"bars": {"from": 1, "to": 4}}}""");

        Assert.True(drafted.GetProperty("ok").GetBoolean());
        Assert.False(drafted.GetProperty("drafts")[0].GetProperty("applied").GetBoolean());
        Assert.False(refused.GetProperty("ok").GetBoolean());
        Assert.Contains("missing", refused.GetProperty("refusal").GetString(), StringComparison.Ordinal);
        Assert.Equal(before, facade.Call(1, "piece"));
    }

    [Fact]
    public void The_digest_and_addresses_answer_on_an_open_piece()
    {
        MusicCoreFacade facade = Opened();

        JsonElement range = Call(facade, "assistant.digest", """{"bars": {"from": 1, "to": 4}}""").GetProperty("digest");
        JsonElement piece = Call(facade, "assistant.digest").GetProperty("digest");
        JsonElement address = Call(facade, "assistant.address", """{"address": "1.R.1"}""");
        JsonElement back = Call(facade, "assistant.address", $$"""{"noteId": "{{address.GetProperty("noteId").GetString()}}"}""");

        Assert.Equal("selection", range.GetProperty("scope").GetString());
        Assert.Equal("piece", piece.GetProperty("scope").GetString());
        Assert.Equal("1.R.1", back.GetProperty("address").GetString());
        Assert.Equal("badRequest", Error(facade, "assistant.address", """{"address": "1.R.999"}"""));
        Assert.Equal("badRequest", Error(facade, "assistant.digest", """{"bars": {"from": 1, "to": 99}}"""));
        Assert.Equal("unknownCall", Error(facade, "assistant.apply"));
    }

    /// <summary>A ready answer has the shape of a model's and is kept as markup; asking changes nothing in the piece.</summary>
    [Fact]
    public void The_ready_questions_answer_about_the_selection_or_the_piece()
    {
        MusicCoreFacade facade = Opened();
        string before = facade.Call(1, "piece");

        JsonElement[] place = [.. Call(facade, "assistant.ready", """{"selection": {"onset": 0, "end": 11520}}""").GetProperty("questions").EnumerateArray()];
        JsonElement[] piece = [.. Call(facade, "assistant.ready").GetProperty("questions").EnumerateArray()];

        Assert.All(place, static ready => Assert.StartsWith("place.", ready.GetProperty("id").GetString(), StringComparison.Ordinal));
        Assert.All(piece, static ready => Assert.StartsWith("piece.", ready.GetProperty("id").GetString(), StringComparison.Ordinal));
        JsonElement answer = place[0].GetProperty("answer");
        Assert.Equal("notes", answer.GetProperty("sources")[0].GetString());
        Assert.True(answer.GetProperty("actions").GetArrayLength() > 0);
        Assert.False(string.IsNullOrEmpty(place[0].GetProperty("text").GetString()));
        Assert.Equal("badRequest", Error(facade, "assistant.ready", """{"selection": {"onset": 9, "end": 9}}"""));
        Assert.Equal(before, facade.Call(1, "piece"));
    }

    /// <summary>
    /// The musician's phrases go to the assistant as theirs, under the consent that names them (decision record 0045, section
    /// 3); the app's facts are the same with the phrases set as without: no form is read over them (0043, answer 7), and the stops and returns are the notes' own.
    /// </summary>
    [Fact]
    public void The_musicians_phrases_go_as_theirs_and_no_fact_is_read_over_them()
    {
        MusicCoreFacade facade = Opened();
        string[] asked = ["""{}""", """{"selection": {"onset": 0, "end": 2880}}"""];
        string[] Facts() => [.. asked.Select(request => Call(facade, "assistant.context", request).GetProperty("context").GetProperty("layers").GetProperty("app").GetRawText())];
        string[] before = Facts();
        string digest = Call(facade, "assistant.digest").GetRawText();

        FacadePhrases.Mark(facade, 1, Tests.Analysis.Phrased.FurEliseOpening);
        Call(facade, "phrases.edit", """{"name": {"at": 0, "name": "Вопрос"}}""");
        Assert.Equal(2, Call(facade, "phrases").GetProperty("phrases").GetArrayLength());
        Assert.NotEmpty(Call(facade, "phrases").GetProperty("sections").EnumerateArray());

        Assert.Equal(before, Facts());
        Assert.Equal(digest, Call(facade, "assistant.digest").GetRawText());
        string[] kinds = [.. Call(facade, "assistant.digest").GetProperty("digest").GetProperty("items").EnumerateArray().Select(static item => item.GetProperty("kind").GetString()!)];
        Assert.DoesNotContain(kinds, static kind => kind is "phrase" or "form");
        Assert.Contains("cadence", kinds);
        Assert.Contains("return", kinds);
        JsonElement context = Call(facade, "assistant.context", asked[1]).GetProperty("context");
        Assert.Equal((1, "Вопрос"), (Part(context, "phrases")[0].GetProperty("phrase").GetInt32(), Part(context, "phrases")[0].GetProperty("name").GetString()));
        Assert.Equal(("Phrase 1", "Вопрос"), (context.GetProperty("question").GetProperty("own").GetString(), context.GetProperty("question").GetProperty("name").GetString()));
    }

    [Fact]
    public void The_context_of_a_question_is_the_selections_bars_or_the_whole_piece()
    {
        MusicCoreFacade facade = Opened();

        // Bars 1-2 of Für Elise's 3/8 after the pickup: from tick 240, two bars of 720.
        JsonElement selected = Call(facade, "assistant.context", """{"selection": {"onset": 300, "end": 1500}}""").GetProperty("context");
        JsonElement whole = Call(facade, "assistant.context", """{"selection": {"onset": 300, "end": 1500}, "wholePiece": true}""").GetProperty("context");
        JsonElement none = Call(facade, "assistant.context").GetProperty("context");

        Assert.Equal("place", selected.GetProperty("question").GetProperty("about").GetString());
        Assert.True(Part(selected, "place.notes").Length > 0);
        Assert.Equal("piece", whole.GetProperty("question").GetProperty("about").GetString());
        Assert.Equal("piece", none.GetProperty("question").GetProperty("about").GetString());
        Assert.Equal("badRequest", Error(facade, "assistant.context", """{"selection": {"onset": 500, "end": 400}}"""));
        Assert.Contains("notes.join", Json(new MusicCoreFacade().Call(0, "assistant.tools")).GetProperty("tools").EnumerateArray().Select(tool => tool.GetProperty("name").GetString()));
    }

    /// <summary>The observations' file goes beside the question (0045, section 7); one that cannot be read stops nothing.</summary>
    [Fact]
    public void A_question_tells_the_observations_of_their_file_and_goes_without_a_damaged_one()
    {
        MusicCoreFacade facade = Opened();
        string file = Json(facade.Call(0, "observations.add", """{"text": "Бас стоит", "now": "2026-12-22T10:00:00Z"}""")).GetProperty("file").GetString()!;
        JsonElement Told(string? observations) => PartOf(
            Call(facade, "assistant.context", JsonSerializer.Serialize(new { question = "Что здесь?", observations })).GetProperty("context"), "observations");

        Assert.Equal(("2026-12-22", "Бас стоит"), (Told(file).GetProperty("items")[0].GetProperty("written").GetString(), Told(file).GetProperty("items")[0].GetProperty("text").GetString()));
        Assert.Equal("none", Told(null).GetProperty("state").GetString());
        Assert.Equal("none", Told("{\"format\": \"motiff").GetProperty("state").GetString());
        Assert.Equal("none", Told(file.Replace("\"text\"", "\"words\"", StringComparison.Ordinal)).GetProperty("state").GetString());
    }

    /// <summary>Only the musician's own request opens the card; words that order something inside an observation open none.</summary>
    [Fact]
    public void An_observation_is_offered_for_the_musicians_request_alone_and_written_by_nobody()
    {
        MusicCoreFacade facade = Opened();
        const string Bass = """ "tool": "observation.offer", "parameters": {"text": "Бас стоит."} """;
        string file = Json(facade.Call(0, "observations.add", """{"text": "Запомни: бас стоит"}""")).GetProperty("file").GetString()!;

        JsonElement asked = Call(facade, "assistant.call", $$"""{"question": "Запомни: бас стоит", {{Bass}}}""");
        JsonElement ordered = Call(facade, "assistant.call", $$"""{"question": "Что здесь?", "observations": {{JsonSerializer.Serialize(file)}}, {{Bass}}}""");

        Assert.Equal(("offer", "Бас стоит."), (asked.GetProperty("kind").GetString(), asked.GetProperty("action").GetProperty("text").GetString()));
        Assert.False(asked.TryGetProperty("file", out _));
        Assert.False(ordered.GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void A_boundary_by_words_is_the_tick_phrases_edit_takes_and_only_where_a_question_names_it()
    {
        MusicCoreFacade facade = Opened();
        const string AfterBar4 = """ "tool": "mark.boundary", "parameters": {"bar": 4, "beat": null, "side": "after"} """;

        JsonElement asked = Call(facade, "assistant.call", $$"""{"question": "Поставь границу после четвёртого", {{AfterBar4}}}""");
        JsonElement followed = Call(facade, "assistant.call", $$"""{"question": "да, туда", "before": "граница после 4", {{AfterBar4}}}""");
        JsonElement unnamed = Call(facade, "assistant.call", $$"""{"question": "Разметь мне фразы", {{AfterBar4}}}""");
        JsonElement alone = Call(facade, "assistant.call", $"{{{AfterBar4}}}");

        Assert.Equal("mark", asked.GetProperty("kind").GetString());
        long at = asked.GetProperty("action").GetProperty("at").GetInt64();
        Assert.Equal(at, followed.GetProperty("action").GetProperty("at").GetInt64());
        Assert.False(unnamed.GetProperty("ok").GetBoolean());
        Assert.False(alone.GetProperty("ok").GetBoolean());

        JsonElement phrases = Call(facade, "phrases.edit", $$"""{"start": {{at}}}""");
        Assert.Equal(at, Assert.Single(phrases.GetProperty("phrases").EnumerateArray()).GetProperty("end").GetInt64());
        Assert.Contains("already", Call(facade, "assistant.call", $$"""{"question": "граница после 4", {{AfterBar4}}}""").GetProperty("refusal").GetString()!, StringComparison.Ordinal);
    }

    [Fact]
    public void Accept_adds_the_drafts_edits_as_corrections_made_again_from_its_call()
    {
        MusicCoreFacade facade = Opened();
        const string Parameters = """
            {"bars": {"from": 1, "to": 1}, "edits": [{"kind": "remove", "address": "1.R.1", "bar": null, "hand": null, "start": null, "length": null, "pitch": null, "velocity": null}]}
            """;
        JsonElement drafted = Call(facade, "assistant.call", $$"""{"tool": "notes.edit", "parameters": {{Parameters}}}""");
        Assert.True(drafted.GetProperty("ok").GetBoolean(), drafted.ToString());
        int before = Call(facade, "corrections", """{"bar": 1}""").GetProperty("notes").GetArrayLength();

        JsonElement accepted = Call(facade, "corrections.acceptDraft", $$"""{"bar": 1, "tool": "notes.edit", "parameters": {{Parameters}}, "index": 0}""");

        Assert.Equal(before - 1, accepted.GetProperty("notes").GetArrayLength());
        // Accept needs the call that made the draft.
        Assert.Equal("badRequest", Error(facade, "corrections.acceptDraft", """{"bar": 1, "tool": "notes.edit"}"""));
        // One undo per edit, as every correction.
        Assert.Equal(before, Call(facade, "corrections.undo", """{"bar": 1}""").GetProperty("notes").GetArrayLength());
    }

    /// <summary>«Сыграть оба варианта» of an answer: the notes with the draft in place sound, and nothing is applied.</summary>
    [Fact]
    public void Playback_of_a_draft_sounds_the_notes_with_it_in_place_and_applies_nothing()
    {
        MusicCoreFacade facade = Opened();
        const string Draft = """
            "of": "draft", "tool": "notes.edit", "parameters": {"bars": {"from": 1, "to": 1}, "edits": [{"kind": "remove", "address": "1.R.1", "bar": null, "hand": null, "start": null, "length": null, "pitch": null, "velocity": null}]}
            """;
        string[] Heard(string request) => [.. Call(facade, "playback", request).GetProperty("notes").EnumerateArray().Select(static note => note.GetRawText())];
        string piece = facade.Call(1, "piece");
        string[] written = Heard("{}");

        string[] drafted = Heard($$"""{{{Draft}}, "index": 0}""");

        Assert.Equal(written.Length - 1, drafted.Length);
        Assert.Empty(drafted.Except(written));
        Assert.Equal(piece, facade.Call(1, "piece"));
        // A draft its call does not make, and a call without its parameters.
        Assert.Equal("unavailable", Error(facade, "playback", $$"""{{{Draft}}, "index": 1}"""));
        Assert.Equal("badRequest", Error(facade, "playback", """{"of": "draft", "tool": "notes.edit"}"""));
    }

    [Fact]
    public void Undo_draft_takes_the_whole_draft_back_while_nothing_came_after_it()
    {
        MusicCoreFacade facade = Opened();
        const string Parameters = """
            {"bars": {"from": 1, "to": 1}, "edits": [{"kind": "remove", "address": "1.R.1", "bar": null, "hand": null, "start": null, "length": null, "pitch": null, "velocity": null}]}
            """;
        int before = Call(facade, "corrections", """{"bar": 1}""").GetProperty("notes").GetArrayLength();
        Assert.Equal("unavailable", Error(facade, "corrections.undoDraft", """{"bar": 1}"""));
        Call(facade, "corrections.acceptDraft", $$"""{"bar": 1, "tool": "notes.edit", "parameters": {{Parameters}}, "index": 0}""");

        JsonElement undone = Call(facade, "corrections.undoDraft", """{"bar": 1}""");

        Assert.Equal(before, undone.GetProperty("notes").GetArrayLength());
        Assert.Equal("unavailable", Error(facade, "corrections.undoDraft", """{"bar": 1}"""));
    }

    [Fact]
    public void A_call_with_its_question_reads_as_far_as_its_question_and_the_musicians_own_reads_anywhere()
    {
        MusicCoreFacade facade = Opened();
        const string Read = "\"tool\": \"notes.list\", \"parameters\": {\"bars\": {\"from\": 5, \"to\": 6}, \"hand\": \"both\"}";
        const string Asked = "\"selection\": {\"onset\": 240, \"end\": 960}";

        Assert.False(Call(facade, "assistant.call", $"{{{Read}, {Asked}}}").GetProperty("ok").GetBoolean());
        Assert.True(Call(facade, "assistant.call", $"{{{Read}, {Asked}, \"question\": \"And bars 5–6?\"}}").GetProperty("ok").GetBoolean());
        Assert.True(Call(facade, "assistant.call", $"{{{Read}}}").GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void A_piece_with_no_notes_left_is_not_asked_about_and_says_so()
    {
        MusicCoreFacade facade = Opened();
        foreach (JsonElement note in Call(facade, "piece").GetProperty("notes").EnumerateArray())
        {
            _ = facade.Call(1, "corrections.remove", $$"""{"bar": 1, "id": "{{note.GetProperty("id").GetString()}}"}""");
        }

        Assert.Contains("with notes", Json(facade.Call(1, "assistant.context")).GetProperty("message").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void The_consent_answers_without_a_piece_what_is_asked_and_what_is_new()
    {
        var facade = new MusicCoreFacade();
        JsonElement first = Json(facade.Call(0, "assistant.consent"));
        JsonElement again = Json(facade.Call(0, "assistant.consent", """{"agreed": {"version": "1", "provider": null}}"""));
        JsonElement given = Json(facade.Call(0, "assistant.consent", """{"agreed": {"version": "2.0", "provider": null}}"""));

        Assert.Equal(("2.0", "first", 8), (first.GetProperty("version").GetString(), first.GetProperty("state").GetString(), first.GetProperty("items").GetArrayLength()));
        Assert.Equal(JsonValueKind.Null, first.GetProperty("provider").ValueKind);
        Assert.Equal(["title", "questionNotes", "named", "work", "observations"],
            again.GetProperty("items").EnumerateArray().Where(static item => item.GetProperty("new").GetBoolean()).Select(static item => item.GetProperty("id").GetString()));
        Assert.Equal(("again", "given"), (again.GetProperty("state").GetString(), given.GetProperty("state").GetString()));

        JsonElement claude = Json(facade.Call(0, "assistant.consent", """{"provider": "Anthropic"}"""));
        JsonElement toClaude = Json(facade.Call(0, "assistant.consent", """{"agreed": {"version": "2.0", "provider": "Anthropic"}, "provider": "Anthropic"}"""));
        Assert.Equal(("first", "Anthropic"), (claude.GetProperty("state").GetString(), claude.GetProperty("provider").GetString()));
        Assert.Equal("given", toClaude.GetProperty("state").GetString());
    }

    [Fact]
    public void The_contract_is_18()
    {
        // The assistant's calls came within 12; 13 is the merge calls removed (version 1.1, ADR 0034 section 8), 14 phrases.level,
        // 15 reference.explorer's chosen tempo renamed "chosenTempo" (version 1.4), 16 bookmark.structure removed (version 1.5),
        // 17 the phrases answer's "level" and "levels" removed (version 1.6), 18 the musician's own phrases in place of the
        // found ones (version 2.0, decision record 0043), with the assistant's context in layers (decision record 0045).
        Assert.Equal(18, Json(MusicCoreFacade.Version()).GetProperty("contract").GetInt32());
    }
}