using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Events;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>The links in an answer (the Assistant links proposal, option А, 2026-12-09): what a citation shows, the terms, the questions to ask next and the actions under it.</summary>
public class AnswerLinksTests
{
    private static readonly IReadOnlySet<string> s_known = new HashSet<string> { "chord.1.1", "chord.2.1", "form.a", "key.1" };

    /// <summary>A context with two chords in A minor, a section and a key, as the digest writes them, and the terms.</summary>
    private static JsonElement Context(bool terms = true) => Json("""
        {"digest": {"items": [
          {"id": "chord.1.1", "kind": "chord", "certainty": "inferred", "text": "Am, bar 1, beat 1", "shows": "Am", "bars": {"from": 1, "to": 1},
           "chord": {"step": 5, "alter": 0, "type": "minor", "key": {"fifths": 0, "mode": "minor"}, "numeral": "i", "function": "tonic"}},
          {"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "E, bar 2, beat 1", "shows": "E", "bars": {"from": 2, "to": 2},
           "chord": {"step": 2, "alter": 0, "type": "major", "key": {"fifths": 0, "mode": "minor"}, "numeral": "V", "function": "dominant"}},
          {"id": "form.a", "kind": "form", "certainty": "inferred", "text": "A, bars 1–16", "shows": "section A", "bars": {"from": 1, "to": 16}},
          {"id": "key.1", "kind": "key", "certainty": "detected", "text": "A minor, bars 1–16", "shows": "A minor", "bars": {"from": 1, "to": 16}, "key": {"fifths": 0, "mode": "minor"}}
        ], "ids": ["chord.1.1", "chord.2.1", "form.a", "key.1"]}
        """ + (terms ? ", " + Terms(Words.Russian)[1..^1] : "") + "}");

    private static string Terms(Words words) => Written(json =>
    {
        json.WriteStartObject();
        AnswerTerms.Write(json, words);
        json.WriteEndObject();
    });

    [Fact]
    public void A_term_the_context_lists_is_linked_when_its_words_name_it_and_stays_plain_words_otherwise()
    {
        CheckedAnswer answer = AnswerCheck.Check(
            "Это [[term.tonic|тоника]], рядом на [[term.circleOfFifths|квинтовом круге]] — [[term.dominant|тональность]], [[term.sequence]] и [[term.unknown|что-то]] [[chord.1.1]].",
            s_known, Context(), Words.Russian);

        Assert.False(answer.FellBack);
        Assert.Equal(
            "Это [[term.tonic|тоника]], рядом на [[term.circleOfFifths|квинтовом круге]] — тональность, [[term.sequence|секвенция]] и что-то [[chord.1.1]].",
            answer.Text);
        Assert.Equal(["tonic", "circleOfFifths", "sequence"], answer.Parts.Select(part => part.Term).OfType<string>());
        Assert.Equal("квинтовом круге", answer.Parts.Single(part => part.Term == "circleOfFifths").Text);
        Assert.Equal(["chord.1.1"], AnswerCheck.Cited(answer.Text));
    }

    [Fact]
    public void A_term_is_never_a_citation_and_a_device_that_lists_no_terms_gets_plain_words()
    {
        Assert.Equal(AnswerCheck.NoCitation, AnswerCheck.Check("Это [[term.tonic|тоника]].", s_known, Context(), Words.Russian).Reason);

        CheckedAnswer old = AnswerCheck.Check("Это [[term.tonic|тоника]] [[chord.1.1]].", s_known, Context(terms: false), Words.Russian);

        Assert.Equal("Это тоника [[chord.1.1]].", old.Text);
    }

    [Theory]
    [InlineData("квинтового круга", "circleOfFifths", true)]
    [InlineData("circle of fifths", "circleOfFifths", true)]
    [InlineData("тонику", "tonic", true)]
    [InlineData("тональность", "tonic", false)]
    [InlineData("альбертиевых басов", "albertiBass", true)]
    [InlineData("басов", "albertiBass", false)]
    [InlineData("одноимённой тональности", "parallelKey", true)]
    [InlineData("одноименный минор", "parallelKey", false)]
    public void Words_name_a_term_in_any_case_of_its_own_words(string label, string term, bool names) =>
        Assert.Equal(names, AnswerTerms.Find(term)!.IsNamedBy(label));

    [Fact]
    public void Questions_to_ask_next_leave_the_text_at_most_two_and_never_with_the_template()
    {
        CheckedAnswer answer = AnswerCheck.Check(
            "Держится на [[chord.1.1]] и [[chord.2.1]].\n[[ask|Где ещё звучит этот оборот?]]\n[[ask|Как это сыграть?]]\n[[ask|Третий?]]\n[[ask|Где ещё звучит этот оборот?]]",
            s_known, Context(), Words.Russian);
        CheckedAnswer failed = AnswerCheck.Check("Красиво. [[ask|Почему?]]", s_known, Context(), Words.Russian);

        Assert.Equal("Держится на [[chord.1.1]] и [[chord.2.1]].", answer.Text);
        Assert.Equal(["Где ещё звучит этот оборот?", "Как это сыграть?"], answer.Asks);
        Assert.True(failed.FellBack);
        Assert.Empty(failed.Asks);
        Assert.DoesNotContain("[[ask", failed.Text, StringComparison.Ordinal);
    }

    [Fact]
    public void The_cited_facts_lead_to_listening_the_circle_and_the_map_by_a_fixed_rule()
    {
        CheckedAnswer chords = AnswerCheck.Check("Держится на [[chord.1.1]] и [[chord.2.1]] в [[form.a]].", s_known, Context(), Words.Russian);
        CheckedAnswer key = AnswerCheck.Check("Пьеса в [[key.1]].", s_known, Context(), Words.English);

        Assert.Equal(
            [(AnswerActionKind.Listen, "Послушать Am → E"), (AnswerActionKind.Circle, "Квинтовый круг: ля минор"), (AnswerActionKind.Map, "Открыть карту пьесы")],
            chords.Actions.Select(action => (action.Kind, action.Label)));
        Assert.Equal((1, 2), chords.Actions[0].Bars);
        Assert.Equal(
            [(AnswerActionKind.Listen, "Listen to bars 1–8"), (AnswerActionKind.Circle, "Circle of fifths: A minor"), (AnswerActionKind.Map, "Open the piece map")],
            key.Actions.Select(action => (action.Kind, action.Label)));
        Assert.Empty(AnswerActions.Of([], Context(), Words.English));
    }

    [Fact]
    public void A_reply_carries_the_questions_and_the_actions_only_when_it_has_them()
    {
        CheckedAnswer answer = AnswerCheck.Check("На [[chord.1.1]].\n[[ask|Почему?]]", s_known, Context(), Words.Russian);

        string written = Written(TurnReply.Answered(answer).Write);
        JsonElement reply = Json(written);

        Assert.Equal(["Почему?"], reply.GetProperty("asks").EnumerateArray().Select(ask => ask.GetString()));
        JsonElement listen = reply.GetProperty("actions")[0];
        Assert.Equal(("listen", "Послушать Am", 1, 1), (listen.GetProperty("kind").GetString(), listen.GetProperty("label").GetString(), listen.GetProperty("bars").GetProperty("from").GetInt32(), listen.GetProperty("bars").GetProperty("to").GetInt32()));
        Assert.Equal(["Почему?"], TurnReply.Read(reply)!.Asks);
        string plain = Written(TurnReply.Answered(AnswerCheck.Check("Факт [[x.1]].", new HashSet<string> { "x.1" }, default, Words.Russian)).Write);
        Assert.DoesNotContain("asks", plain, StringComparison.Ordinal);
        Assert.DoesNotContain("actions", plain, StringComparison.Ordinal);
    }

    [Fact]
    public void A_chord_of_the_digest_shows_its_symbol_and_opens_the_references_card_with_its_step_in_the_key()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        JsonElement context = AssistantContext.OfRange(piece, 1, 8);

        JsonElement chord = context.GetProperty("digest").GetProperty("items").EnumerateArray().First(item => item.GetProperty("kind").GetString() == "chord");

        string shows = chord.GetProperty("shows").GetString()!;
        Assert.StartsWith(shows, chord.GetProperty("text").GetString(), StringComparison.Ordinal);
        JsonElement card = chord.GetProperty("chord");
        Assert.InRange(card.GetProperty("step").GetInt32(), 0, 6);
        Assert.NotNull(ChordReference.Parse(card.GetProperty("type").GetString()));
        Assert.Equal("minor", card.GetProperty("key").GetProperty("mode").GetString());
        Assert.False(string.IsNullOrEmpty(card.GetProperty("numeral").GetString()));
        Assert.Equal(AnswerTerms.All.Count, context.GetProperty("terms").GetArrayLength());
        Assert.DoesNotContain(AnswerTerms.All, term => AnswerCheck.Known(context, []).Contains(term.Id));
    }

    [Fact]
    public void A_chord_link_opens_the_chord_its_symbol_names_not_the_key_signatures_spelling()
    {
        var aMinor = new MusicalKey(0, KeyMode.Minor);
        var flatTwo = new ChordLabel(10, ChordQuality.Major);

        DigestChord card = DigestChord.Of(flatTwo, aMinor, aMinor, Words.English);

        Assert.StartsWith("B♭", flatTwo.Symbol(aMinor), StringComparison.Ordinal);
        Assert.Equal((6, -1), (card.Step, card.Alter));
    }

    [Fact]
    public void The_piece_digest_shows_a_key_a_section_and_a_phrase_by_their_names()
    {
        JsonElement items = AssistantContext.OfPiece(Open(FurElise(), words: Words.Russian)).GetProperty("digest").GetProperty("items");

        JsonElement key = items.EnumerateArray().First(item => item.GetProperty("kind").GetString() == "key");
        Assert.Equal("ля минор", key.GetProperty("shows").GetString());
        Assert.Equal((0, "minor"), (key.GetProperty("key").GetProperty("fifths").GetInt32(), key.GetProperty("key").GetProperty("mode").GetString()));
        Assert.StartsWith("часть ", items.EnumerateArray().First(item => item.GetProperty("kind").GetString() == "form").GetProperty("shows").GetString(), StringComparison.Ordinal);
        Assert.Equal("фраза 1", items.EnumerateArray().First(item => item.GetProperty("kind").GetString() == "phrase").GetProperty("shows").GetString());
        Assert.False(items.EnumerateArray().First(item => item.GetProperty("kind").GetString() == "summary").TryGetProperty("shows", out _));
    }

    private static string Written(Action<Utf8JsonWriter> write)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer, new JsonWriterOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }))
        {
            write(json);
        }

        return Encoding.UTF8.GetString(buffer.ToArray());
    }
}