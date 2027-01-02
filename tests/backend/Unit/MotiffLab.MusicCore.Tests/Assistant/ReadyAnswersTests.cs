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
    private static IReadOnlyList<ReadyAnswer> Asked(ImportedPiece score, (int From, int To)? place) => place is { } bars ? AskedOf(score, bars) : AskedOf(score);

    private static IReadOnlyList<ReadyAnswer> AskedOf(ImportedPiece score, params (int From, int To)[] places) => ReadyAnswers.Of(
        new AssistantPiece(score, score.Notes, [], Words.Russian),
        [.. places.Select(bars => TickSpan.FromBounds(score.Meter.GetBar(bars.From).Span.Onset, score.Meter.GetBar(bars.To).Span.End))]);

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
    public void A_question_with_no_answer_is_not_offered_and_makes_no_guess()
    {
        IReadOnlyList<ReadyAnswer> all = Asked(Score(Bar("C"), Bar("?"), Bar("?"), Bar("F"), Bar("G"), Bar("C")), (1, 3));

        Assert.DoesNotContain(all, static ready => ready.Id == "place.harmony");
        ReadyAnswer same = Of(all, "place.sameHarmony");
        Assert.False(same.Listed);
        Assert.Equal("Ответа нет: больше половины аккордов этого места осталось без имени.", Lead(same));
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
    public void Two_places_are_told_how_many_bars_are_the_same_and_where_the_notes_differ()
    {
        // Bars 1-4 and 5-8: the third bars differ.
        ReadyAnswer notes = Of(AskedOf(Score(Bar("C"), Bar("F"), Bar("G"), Bar("C"), Bar("C"), Bar("F"), Bar("C"), Bar("C")), (1, 4), (5, 8)), "places.notes");

        Assert.Equal("Чем различаются ноты?", notes.Question);
        Assert.Equal("Одинаковых тактов 3 из 4.", Lead(notes));
        AnswerTable other = Assert.Single(notes.Answer.More.OfType<AnswerTable>());
        Assert.Equal(["1–4", "5–8"], other.Columns);
        Assert.Equal([new AnswerPlace(1, 4), new AnswerPlace(5, 8)], Assert.Single(notes.Answer.Actions).Places);
    }

    [Fact]
    public void Places_that_hold_the_same_notes_and_ones_of_unlike_length_are_told_so()
    {
        ImportedPiece score = Score(Bar("C"), Bar("F"), Bar("C"), Bar("F"), Bar("G"));

        Assert.Equal("Такт за тактом ноты одинаковые.", Lead(Of(AskedOf(score, (1, 2), (3, 4)), "places.notes")));
        Assert.Contains("«3–5» длиннее на 1 такт.", Of(AskedOf(score, (1, 2), (3, 5)), "places.notes").Text, StringComparison.Ordinal);
        Assert.Equal("То же на квинту выше.", Lead(Of(AskedOf(score, (1, 1), (5, 5)), "places.notes")));
        Assert.Equal("Одинаковых по нотам тактов в этих двух местах нет.", Lead(Of(AskedOf(Score(Bar("D"), Bar("?")), (1, 1), (2, 2)), "places.notes")));
        ImportedPiece meters = score with { Meter = new MeterMap([new MeterChange(Tick.Zero, TimeSignature.CommonTime), new MeterChange(new Tick(2 * 1920), new TimeSignature(2, 2))]) };
        Assert.Equal("Размер в этих двух местах разный, поэтому такты не сравниваются.", Lead(Of(AskedOf(meters, (1, 2), (3, 4)), "places.notes")));
    }

    [Fact]
    public void The_harmony_all_the_places_share_is_told_by_the_move_they_hold_else_by_their_chords()
    {
        ImportedPiece score = Score(Bar("C"), Bar("F"), Bar("G"), Bar("C"), Bar("F"), Bar("G"), Bar("G"), Bar("C"));

        ReadyAnswer move = Of(AskedOf(score, (1, 3), (4, 6)), "places.harmony");
        Assert.Equal("Похоже, в каждом звучит один и тот же ход гармонии.", Lead(move));
        Assert.Equal([new AnswerRow(new(1, 3), "C → F → G"), new AnswerRow(new(4, 6), "C → F → G")], Assert.IsType<AnswerRows>(Assert.Single(move.Answer.More)).Rows);

        Assert.Equal("Похоже, общих аккордов в этих местах нет.", Lead(Of(AskedOf(score, (1, 1), (2, 2)), "places.harmony")));
        Assert.Equal("Похоже, в этих местах общие аккорды C и G, а общего хода нет.", Lead(Of(AskedOf(Score(Bar("C"), Bar("G"), Bar("F"), Bar("G"), Bar("C")), (1, 2), (4, 5)), "places.harmony")));
        Assert.Equal("Похоже, в этих местах общий аккорд C, а общего хода нет.", Lead(Of(AskedOf(Score(Bar("C"), Bar("F"), Bar("C"), Bar("G")), (1, 2), (3, 4)), "places.harmony")));
    }

    /// <summary>What differs is laid side by side for two places only; what they share is asked of any number.</summary>
    [Fact]
    public void Three_places_are_asked_only_what_they_share_and_one_place_as_before()
    {
        ImportedPiece score = Score(Bar("C"), Bar("F"), Bar("C"), Bar("F"), Bar("C"), Bar("F"));

        Assert.Equal(["places.harmony"], AskedOf(score, (1, 2), (3, 4), (5, 6)).Select(static ready => ready.Id));
        Assert.All(AskedOf(score, (1, 2)), static ready => Assert.StartsWith("place.", ready.Id, StringComparison.Ordinal));
    }

    [Fact]
    public void Places_whose_chords_have_no_names_are_not_asked_what_their_harmony_shares() =>
        Assert.Equal(["places.notes"], AskedOf(Score(Bar("C"), Bar("?"), Bar("?")), (1, 1), (2, 3)).Select(static ready => ready.Id));

    [Fact]
    public void A_piece_with_no_notes_has_no_questions() => Assert.Empty(ReadyAnswers.Of(new AssistantPiece(FurElise(), [], [], Words.Russian), []));
}