using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Events;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>What an answer may link and how the app names it: the terms, the names facts show, the bars.</summary>
public class AnswerLinksTests
{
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
    public void A_chord_of_the_digest_shows_its_symbol_and_opens_the_references_card_with_its_step_in_the_key()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        JsonElement context = AssistantContext.OfRange(piece, 1, 8);

        JsonElement chord = Part(context, "place.facts").First(item => item.GetProperty("kind").GetString() == "chord");

        string shows = chord.GetProperty("shows").GetString()!;
        Assert.StartsWith(shows, chord.GetProperty("text").GetString(), StringComparison.Ordinal);
        JsonElement card = chord.GetProperty("chord");
        Assert.InRange(card.GetProperty("step").GetInt32(), 0, 6);
        Assert.NotNull(ChordReference.Parse(card.GetProperty("type").GetString()));
        Assert.Equal("minor", card.GetProperty("key").GetProperty("mode").GetString());
        Assert.False(string.IsNullOrEmpty(card.GetProperty("numeral").GetString()));
        Assert.Equal(AnswerTerms.All.Count, context.GetProperty("terms").GetArrayLength());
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
    public void The_piece_digest_shows_a_key_and_a_section_by_their_names()
    {
        JsonElement[] items = Part(AssistantContext.OfPiece(Open(FurElise(), words: Words.Russian)), "piece.facts");

        JsonElement key = items.First(item => item.GetProperty("kind").GetString() == "key");
        Assert.Equal("ля минор", key.GetProperty("shows").GetString());
        Assert.Equal((0, "minor"), (key.GetProperty("key").GetProperty("fifths").GetInt32(), key.GetProperty("key").GetProperty("mode").GetString()));
        Assert.StartsWith("часть ", items.First(item => item.GetProperty("kind").GetString() == "form").GetProperty("shows").GetString(), StringComparison.Ordinal);
        Assert.False(items.First(item => item.GetProperty("kind").GetString() == "summary").TryGetProperty("shows", out _));
    }

    /// <summary>What an answer shows on the screen writes bars by the kit («Такты числами»), while the fact's text, which the model reads, names them in words.</summary>
    [Fact]
    public void A_fact_named_by_its_bars_shows_them_in_numerals()
    {
        JsonElement[] items = Part(AssistantContext.OfPiece(Open(FurElise(), words: Words.Russian)), "piece.facts");

        JsonElement dense = items.First(item => item.GetProperty("kind").GetString() == "density");
        Assert.Equal($"{dense.GetProperty("bars").GetProperty("from").GetInt32()}.", dense.GetProperty("shows").GetString());
        Assert.StartsWith("Такт ", dense.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.StartsWith("0.3–", items.First(item => item.GetProperty("id").GetString() == "new.0").GetProperty("shows").GetString(), StringComparison.Ordinal);
        JsonElement close = items.First(item => item.GetProperty("kind").GetString() == "cadence");
        Assert.EndsWith($" в {close.GetProperty("bars").GetProperty("from").GetInt32()}.", close.GetProperty("shows").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void The_context_tells_the_bars_an_answer_may_name()
    {
        JsonElement bars = AssistantContext.OfPiece(Open(FurElise(), words: Words.Russian)).GetProperty("bars");

        Assert.Equal("""{"from":0,"to":105,"pickup":3,"beats":[{"fromBar":0,"beats":3}]}""", bars.GetRawText());
    }
}