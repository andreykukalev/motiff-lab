using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Ready;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>The questions the app answers itself (canvas NT-13, B-05, B-07b, B-07c, NT-16): only those it can, from the notes alone.</summary>
public class ReadyAnswersTests
{
    private static IReadOnlyList<ReadyAnswer> Asked(ImportedPiece score, (int From, int To)? place) => ReadyAnswers.Of(
        new AssistantPiece(score, score.Notes, [], Words.Russian),
        place is { } bars ? TickSpan.FromBounds(score.Meter.GetBar(bars.From).Span.Onset, score.Meter.GetBar(bars.To).Span.End) : null);

    private static ReadyAnswer Of(IReadOnlyList<ReadyAnswer> all, string id) => Assert.Single(all, ready => ready.Id == id);

    private static string Lead(ReadyAnswer ready) => string.Concat(ready.Answer.Lead.Select(static inline => inline.Text));

    /// <summary>A bar of <see cref="AssistantScores.Score"/> with a triad over it, or a single note no chord is read from.</summary>
    private static string Bar(string chord)
    {
        const string chordTag = "<chord/>";
        const string FSharp = "F♯";
        (string Step, int Octave)[] notes = chord switch
        {
            "C" => [("C", 4), ("E", 4), ("G", 4)],
            "F" => [("F", 4), ("A", 4), ("C", 5)],
            "G" => [("G", 4), ("B", 4), ("D", 5)],
            "D" => [("D", 4), (FSharp, 4), ("A", 4)],
            _ => [("C", 4), ("D", 4), ("E", 4), ("F", 4)],
        };
        return chord == "-" ? Rest(6, 1) : string.Concat(notes.Select((note, index) => Note(note.Step, note.Octave, 6, extra: index == 0 ? "" : chordTag)))
            .Replace($"<step>{FSharp}</step>", "<step>F</step><alter>1</alter>", StringComparison.Ordinal);
    }

    [Fact]
    public void A_place_is_told_where_its_harmony_goes_with_the_chord_that_has_no_name()
    {
        ReadyAnswer harmony = Of(Asked(FurElise(), (1, 8)), "place.harmony");

        Assert.Equal("Похоже, гармония уходит от Am и возвращается.", Lead(harmony));
        AnswerRows moves = Assert.IsType<AnswerRows>(harmony.Answer.More[0]);
        Assert.True(moves.Chords);
        Assert.Equal([new AnswerRow(new(2, 4), "Am → E → Am"), new AnswerRow(new(6, 8), "Am → E → ?")], moves.Rows);
        Assert.Contains("Аккорды без имени: 8.", harmony.Text, StringComparison.Ordinal);
        Assert.Contains("[[bars:2-4]] Am → E → Am", harmony.Text, StringComparison.Ordinal);
        AnswerAction elsewhere = Assert.Single(harmony.Answer.Actions);
        Assert.Equal((AnswerActionKind.Ask, "place.sameHarmony"), (elsewhere.Kind, elsewhere.Question));
    }

    [Fact]
    public void Its_music_coming_back_is_shown_by_places_that_are_heard_in_a_row()
    {
        ReadyAnswer returns = Of(Asked(FurElise(), (1, 8)), "place.returns");

        AnswerPlace[] places = [new(16, 23), new(40, 47), new(54, 61), new(84, 91), new(98, 105)];
        Assert.Equal("Похоже, эта мелодия звучит ещё 5 раз, всегда на той же высоте.", Lead(returns));
        Assert.Equal(places, Assert.IsType<AnswerPlaces>(Assert.Single(returns.Answer.More)).Places);
        AnswerAction all = Assert.Single(returns.Answer.Actions);
        Assert.Equal(AnswerActionKind.PlayAll, all.Kind);
        Assert.Equal(places, all.Places);
    }

    [Fact]
    public void Its_stops_are_told_one_by_one_and_lead_to_those_outside_it()
    {
        IReadOnlyList<ReadyAnswer> all = Asked(FurElise(), (1, 8));
        ReadyAnswer stops = Of(all, "place.stops");
        ReadyAnswer others = Of(all, "place.otherStops");

        Assert.Equal("Похоже, здесь 2 остановки.", Lead(stops));
        Assert.Contains("В 4. мелодия замирает на ноте E", stops.Text, StringComparison.Ordinal);
        Assert.Contains("В 8. мелодия приходит к ноте A", stops.Text, StringComparison.Ordinal);
        Assert.Equal(["Послушать остановку в 4.", "Послушать остановку в 8.", "Где ещё такие остановки"], stops.Answer.Actions.Select(static action => action.Label));
        Assert.Equal(new AnswerPlace(3, 4), stops.Answer.Actions[0].Bars);
        Assert.True(stops.Listed);
        Assert.False(others.Listed);
        Assert.DoesNotContain(Assert.IsType<AnswerPlaces>(others.Answer.More[0]).Places, static place => place.From <= 8);
        Assert.Contains("Здесь первые 9.", others.Text, StringComparison.Ordinal);
    }

    /// <summary>Every question an action asks is answered, and one that cannot be answered is not there.</summary>
    [Theory]
    [InlineData(1, 1)]
    [InlineData(0, 8)]
    [InlineData(4, 4)]
    [InlineData(9, 22)]
    [InlineData(0, 105)]
    public void Only_what_can_be_answered_is_asked(int from, int to)
    {
        IReadOnlyList<ReadyAnswer> all = Asked(FurElise(), (from, to));

        string[] ids = [.. all.Select(static ready => ready.Id)];
        Assert.All(all.SelectMany(static ready => ready.Answer.Actions).Where(static action => action.Kind == AnswerActionKind.Ask), action => Assert.Contains(action.Question, ids));
        Assert.All(all, static ready => Assert.NotEmpty(ready.Answer.Lead));
        Assert.Equal(from == 0 && to == 105 ? 0 : 1, ids.Count(static id => id == "place.returns"));
    }

    [Fact]
    public void A_place_whose_chords_have_no_names_has_no_guess_in_its_answer()
    {
        IReadOnlyList<ReadyAnswer> all = Asked(Score(Bar("C"), Bar("?"), Bar("?"), Bar("F"), Bar("G"), Bar("C")), (1, 3));

        Assert.DoesNotContain(all, static ready => ready.Id == "place.harmony");
        ReadyAnswer same = Of(all, "place.sameHarmony");
        Assert.StartsWith("Ответа нет: без имени 2 из 3", Lead(same), StringComparison.Ordinal);
        Assert.Empty(same.Answer.Actions);
    }

    /// <summary>A move is found by its steps: a place in another key is said to be in it, since its chords are not those the point names.</summary>
    [Fact]
    public void The_same_move_in_another_key_is_told_apart()
    {
        string[] inC = ["C", "F", "G", "C", "-", "C", "G", "C", "G", "-"];
        const string sharp = "<attributes><key><fifths>1</fifths></key></attributes>";
        string[] inG = ["G", "C", "D", "G", "-", "G", "D", "G", "D", "-"];

        ReadyAnswer same = Of(Asked(Score([.. inC.Concat(inC).Select(Bar), .. inG.Concat(inG).Select((chord, index) => (index == 0 ? sharp : "") + Bar(chord))]), (1, 4)), "place.sameHarmony");

        Assert.Contains("Те же ступени в другой тональности, другими аккордами: 21–26 (в соль мажоре), 31–36 (в соль мажоре).", same.Text, StringComparison.Ordinal);
    }

    /// <summary>However many chords lie between, a place that ends on the chord it began with has come back to it.</summary>
    [Fact]
    public void A_long_way_home_is_a_return()
    {
        ReadyAnswer harmony = Of(Asked(Score(Bar("C"), Bar("F"), Bar("G"), Bar("F"), Bar("G"), Bar("C")), (1, 6)), "place.harmony");

        Assert.Equal("Похоже, гармония уходит от C и возвращается.", Lead(harmony));
    }

    [Fact]
    public void The_whole_piece_is_told_how_it_is_built_and_what_comes_back()
    {
        IReadOnlyList<ReadyAnswer> all = Asked(FurElise(), null);

        Assert.Equal(["piece.built", "piece.repeats"], all.Select(static ready => ready.Id));
        Assert.Equal("Похоже, она начинается в ля миноре, в ней 105 тактов.", Lead(all[0]));
        Assert.StartsWith("Похоже, чаще всего возвращается то, что звучит в 0.3–1: ещё 10 раз.", Lead(all[1]), StringComparison.Ordinal);
        Assert.Equal(new AnswerPlace(0, 1) { FromBeat = 3 }, all[1].Answer.Actions[0].Places[0]);
        Assert.Contains("ещё раз", all[1].Text, StringComparison.Ordinal);
    }

    [Fact]
    public void A_piece_with_no_notes_has_no_questions() => Assert.Empty(ReadyAnswers.Of(new AssistantPiece(FurElise(), [], [], Words.Russian), null));
}