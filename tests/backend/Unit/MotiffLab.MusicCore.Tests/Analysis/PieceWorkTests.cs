using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The map's work strip (v1.15 «Полоса работы», <see cref="PieceWork"/>, <see cref="WorkPlaces"/>): fast runs, a hand's
/// travel and the jumps joined into places, the main ones numbered, one verdict, and the doubt each place carries.
/// </summary>
public class PieceWorkTests
{
    private const long Quarter = 480;
    private const long Sixteenth = 120;
    private const long Bar = 4 * Quarter;

    /// <summary>♩ = 120 in tenths of a quarter a minute: a sixteenth is 8 notes a second.</summary>
    private const int Allegro = 1200;

    /// <summary>♩ = 90: a sixteenth is 6 notes a second, no fast run.</summary>
    private const int Andante = 900;

    private static int s_id;

    private static Note N(int pitch, long onset, long duration, Hand? hand = Hand.Right, bool detected = false) => new()
    {
        Id = $"w{Interlocked.Increment(ref s_id):D5}",
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = 0,
        Hand = hand is { } given ? new Attributed<Hand>(given, Attribution.Imported) : null,
        Attribution = detected ? Attribution.Detected(0.9) : Attribution.Imported,
    };

    /// <summary>A quarter C4 a beat in the right hand and a whole C3 in the left, for <paramref name="bars"/> bars of 4/4: nothing to work on.</summary>
    private static List<Note> Calm(int bars)
    {
        var notes = new List<Note>();
        for (int bar = 0; bar < bars; bar++)
        {
            notes.Add(N(48, bar * Bar, Bar, Hand.Left));
            notes.AddRange(Enumerable.Range(0, 4).Select(beat => N(60, (bar * Bar) + (beat * Quarter), Quarter)));
        }

        return notes;
    }

    /// <summary>The right hand's notes in bar <paramref name="bar"/> (from 1) replaced by <paramref name="pitches"/>, one each <paramref name="step"/> ticks.</summary>
    private static List<Note> With(List<Note> notes, int bar, long step, params int[] pitches)
    {
        long start = (bar - 1) * Bar;
        List<Note> kept = [.. notes.Where(note => note.Hand?.Value != Hand.Right || note.Span.Onset.Value < start || note.Span.Onset.Value >= start + Bar)];
        kept.AddRange(pitches.Select((pitch, i) => N(pitch, start + (i * step), step)));
        return kept;
    }

    private static PieceDna Map(int bars, int fresh) =>
        new(1, bars, DnaStatus.Ready, [], DnaStatus.Ready, [], DnaStatus.Ready, [], DnaStatus.Ready, [.. Enumerable.Range(1, fresh)]);

    private static PieceWork Work(List<Note> notes, int bars, int fresh, int tempo = Allegro, bool heard = false, Words words = default) =>
        PieceWork.Of(Map(bars, fresh), notes, MeterMap.Default, tempo, OwnPhrases.None, heard, words)!;

    /// <summary>
    /// Fifteen sixteenths up and down a fifth from the bar line: a run at 8 a second at ♩ = 120, ending an eighth before the
    /// next bar so that it stays in its bar.
    /// </summary>
    private static readonly int[] s_run = [60, 62, 64, 65, 67, 65, 64, 62, 60, 62, 64, 65, 67, 65, 64];

    private static DnaSection Section(string id, string label, int first, int last) =>
        new(id, label, new TickSpan(new Tick((first - 1) * Bar), (last - first + 1) * Bar), first, last, []);

    /// <summary>Phrases of 8 bars, the first with a name.</summary>
    private static readonly OwnPhrases s_theme = OwnPhrases.Of(OwnPhrases.InRow([new Tick(8 * Bar), new Tick(16 * Bar)]), [], [new PhraseName(Tick.Zero, "Тема")], [], null);

    [Fact]
    public void Six_notes_of_one_hand_at_eight_a_second_are_a_fast_run_and_five_or_slower_are_not()
    {
        WorkPlace place = Assert.Single(WorkPlaces.Of(With(Calm(10), 3, Sixteenth, s_run), MeterMap.Default, Allegro));
        WorkEvent run = Assert.Single(place.Events);
        Assert.Equal((WorkKind.Fast, Hand.Right, 3, 3, 1, 8), (run.Kind, run.Hand, run.FirstBar, run.LastBar, run.Count, run.Size));

        Assert.Empty(WorkPlaces.Of(With(Calm(10), 3, Sixteenth, 60, 62, 64, 65, 67), MeterMap.Default, Allegro));
        Assert.Empty(WorkPlaces.Of(With(Calm(10), 3, Sixteenth, s_run), MeterMap.Default, 1190));
    }

    [Fact]
    public void A_hand_covering_more_than_an_octave_and_a_half_in_six_onsets_travels_and_a_held_chord_does_not()
    {
        // Eighths up an arpeggio C4 to G5, 19 semitones: a travel; to F♯5, 18: not; the same span in five onsets: not.
        WorkEvent travel = Assert.Single(Assert.Single(WorkPlaces.Of(With(Calm(10), 4, 2 * Sixteenth, 60, 64, 67, 72, 76, 79, 76, 72), MeterMap.Default, Allegro)).Events);
        Assert.Equal((WorkKind.Travel, 4, 1, 19), (travel.Kind, travel.FirstBar, travel.Count, travel.Size));
        Assert.Empty(WorkPlaces.Of(With(Calm(10), 4, 2 * Sixteenth, 60, 64, 67, 72, 76, 78, 76, 72), MeterMap.Default, Allegro));
        Assert.Empty(WorkPlaces.Of(With(Calm(10), 4, 2 * Sixteenth, 60, 64, 67, 72, 79), MeterMap.Default, Allegro));
    }

    [Fact]
    public void Things_within_two_bars_join_into_a_place_which_is_main_with_three_counted_or_two_kinds()
    {
        List<Note> notes = With(With(With(Calm(20), 3, Sixteenth, s_run), 5, 2 * Sixteenth, 60, 64, 67, 72, 76, 79, 76, 72), 12, Sixteenth, s_run);

        IReadOnlyList<WorkPlace> places = WorkPlaces.Of(notes, MeterMap.Default, Allegro);

        Assert.Equal([(3, 5, 1, true), (12, 12, 0, false)], places.Select(place => (place.FirstBar, place.LastBar, place.Number, place.Main)));
        Assert.Equal([WorkKind.Fast, WorkKind.Travel], places[0].Kinds);
        Assert.Equal(2, places[0].Count);
    }

    [Fact]
    public void At_most_three_places_are_main_the_most_kinds_and_then_the_most_counted_numbered_in_time_order()
    {
        // Four places of fast runs in three bars each, eight bars apart, and one of a run and a travel.
        List<Note> notes = Calm(48);
        foreach (int first in new[] { 2, 10, 18, 26 })
        {
            notes = With(With(With(notes, first, Sixteenth, s_run), first + 1, Sixteenth, s_run), first + 2, Sixteenth, s_run);
        }

        notes = With(With(notes, 40, Sixteenth, s_run), 41, 2 * Sixteenth, 60, 64, 67, 72, 76, 79, 76, 72);

        IReadOnlyList<WorkPlace> places = WorkPlaces.Of(notes, MeterMap.Default, Allegro);

        Assert.Equal([2, 10, 18, 26, 40], places.Select(place => place.FirstBar));
        // The place of two kinds first, then the earliest two of four equal ones; numbered in time order.
        Assert.Equal([1, 2, 0, 0, 3], places.Select(place => place.Number));
    }

    [Fact]
    public void Fur_Elise_is_less_to_learn_than_it_seems_with_two_places_in_the_right_hand()
    {
        // The designer's numbers (product/research/difficulty-2026-12-07): 41 new bars of 106; a run of 32nds in bars 31–37
        // at ♩ = 72, 9.6 a second; the right hand travels in bars 79–81; no hand jumps. The phrases have no
        // names, so a place is its bars.
        JsonObject en = FurElise("en");
        Assert.Equal("less", en["verdict"]!.GetValue<string>());
        Assert.Equal("Less to learn than it seems:", en["head"]!.GetValue<string>());
        Assert.Equal("41 new bars of 106, the rest repeats; no hand jumps anywhere. The work is in two places, both in the right hand.", en["text"]!.GetValue<string>());
        JsonArray places = en["places"]!.AsArray();
        Assert.Equal(
            [
                (1, 31, 37, "fast", "", "the right hand runs in thirty-second-notes up and back, about 10 notes a second"),
                (2, 79, 81, "travel", "", "the right hand climbs 3 octaves and a perfect 5th"),
            ],
            places.Select(place => (place!["number"]!.GetValue<int>(), place["passage"]!["firstBar"]!.GetValue<int>(), place["passage"]!["lastBar"]!.GetValue<int>(), place["kinds"]![0]!.GetValue<string>(), place["place"]!.GetValue<string>(), place["what"]!.GetValue<string>())));
        Assert.Equal("Bars 31–37", places[0]!["bars"]!.GetValue<string>());
        Assert.Equal("bars 79–81 · right, travel of 3 octaves and a perfect 5th", places[1]!["short"]!.GetValue<string>());
        Assert.Equal("Work: bars 31–37, 79–81 · 41 new bars of 106", en["memo"]!.GetValue<string>());
        Assert.Empty(en["caveats"]!.AsArray());
        Assert.True(en["repeatsCounted"]!.GetValue<bool>());

        JsonObject ru = FurElise("ru");
        Assert.Equal("Учить меньше, чем кажется:", ru["head"]!.GetValue<string>());
        Assert.Equal("41 новый такт из 106, остальное — повторы; рука нигде не прыгает. Работа — в двух местах правой руки.", ru["text"]!.GetValue<string>());
        Assert.Equal("правая бежит тридцать вторыми вверх и обратно, около 10 нот в секунду", ru["places"]![0]!["what"]!.GetValue<string>());
        Assert.Equal("правая поднимается на 3 октавы и чистую квинту", ru["places"]![1]!["what"]!.GetValue<string>());
        Assert.Equal("Работа: такты 31–37, 79–81 · 41 новый такт из 106", ru["memo"]!.GetValue<string>());
        Assert.Contains("Не оцениваем растяжки, полифонию, педаль и аппликатуру.", ru["basis"]!.GetValue<string>());
    }

    [Fact]
    public void A_place_is_said_by_the_musicians_own_name_and_its_bars_and_never_by_the_apps_letters()
    {
        // Two phrases of 8 bars, the first named: a run up a fifth and back in bars 3–5, the right hand up two octaves and
        // back in bar 15. The map has a form, and its letters are the app's own.
        List<Note> notes = With(With(With(Calm(16), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run);
        notes = With(notes, 15, 2 * Sixteenth, 60, 67, 72, 79, 84, 79, 72, 64);
        PieceDna map = Map(16, 16) with { Form = [Section("section_1", "A", 1, 8), Section("section_2", "B", 9, 16)] };

        PieceWork en = PieceWork.Of(map, notes, MeterMap.Default, Allegro, s_theme, heard: false, Words.English)!;
        PieceWork ru = PieceWork.Of(map, notes, MeterMap.Default, Allegro, s_theme, heard: false, Words.Russian)!;

        Assert.Equal(WorkVerdict.One, en.Verdict);
        WorkPlace run = en.Main[0];
        Assert.Equal(("Тема", "the right hand runs in sixteenth-notes up and back, about 8 notes a second"), (run.Place, run.What));
        Assert.Equal("Тема: right, fast notes · bars 3–5", run.Short);
        Assert.Equal("the right hand plays fast notes in bars 3–5. 1 smaller place besides.", en.Text);
        Assert.Equal("Smaller: bar 15 · right, travel of 2 octaves", en.Smaller);
        Assert.Equal("Work: bars 3–5 · 16 new bars of 16", en.Memo);
        Assert.Equal(("Тема", "правая бежит шестнадцатыми вверх и обратно, около 8 нот в секунду"), (ru.Main[0].Place, ru.Main[0].What));
        Assert.Equal("правая рука играет быстрые ноты в тактах 3–5. Ещё 1 место поменьше.", ru.Text);
        Assert.Equal("Поменьше: такт 15 · правая, перемещение на 2 октавы", ru.Smaller);
        Assert.Equal(("", "правая поднимается на 2 октавы и возвращается"), (ru.Places[1].Place, ru.Places[1].What));
    }

    [Theory]
    [InlineData(new[] { 60, 61, 60, 61, 62, 61 }, WorkShape.Still)]
    [InlineData(new[] { 60, 62, 64, 65, 67, 69 }, WorkShape.Up)]
    [InlineData(new[] { 72, 71, 69, 67, 65, 64 }, WorkShape.Down)]
    [InlineData(new[] { 60, 64, 67, 72, 67, 62 }, WorkShape.UpAndBack)]
    [InlineData(new[] { 72, 67, 64, 60, 64, 70 }, WorkShape.DownAndBack)]
    [InlineData(new[] { 60, 64, 67, 64, 60, 64, 67, 64 }, WorkShape.UpAndBack)]
    public void A_hand_line_goes_up_down_or_there_and_back_and_within_a_whole_tone_stays(int[] line, WorkShape shape) =>
        Assert.Equal(shape, WorkPlaces.ShapeOf(line));

    [Fact]
    public void One_main_place_holds_the_work_and_the_smaller_ones_are_listed()
    {
        // A three-bar run in bars 3–5, a one-bar run in bar 12: one main place and one smaller.
        List<Note> notes = With(With(With(With(Calm(16), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run), 12, Sixteenth, s_run);

        PieceWork work = Work(notes, 16, 16);

        Assert.Equal(WorkVerdict.One, work.Verdict);
        Assert.Equal(("The work is in one place:", "the right hand plays fast notes in bars 3–5. 1 smaller place besides."), (work.Head, work.Text));
        Assert.Equal("Smaller: bar 12 · right, fast notes", work.Smaller);
        Assert.Equal("Work: bars 3–5 · 16 new bars of 16", work.Memo);
        PieceWork ru = Work(notes, 16, 16, words: Words.Russian);
        Assert.Equal(("Работа собрана в одном месте:", "правая рука играет быстрые ноты в тактах 3–5. Ещё 1 место поменьше."), (ru.Head, ru.Text));
        Assert.Equal("Поменьше: такт 12 · правая, быстрые ноты", ru.Smaller);
    }

    [Fact]
    public void Two_or_three_main_places_only_smaller_ones_or_none_have_their_own_verdicts()
    {
        List<Note> two = With(With(With(With(With(With(Calm(20), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run), 12, Sixteenth, s_run), 13, Sixteenth, s_run), 14, Sixteenth, s_run);
        PieceWork several = Work(two, 20, 20);
        Assert.Equal((WorkVerdict.Several, "The work is in two places:", "bars 3–5 and 12–14, both in the right hand."), (several.Verdict, several.Head, several.Text));
        Assert.Equal(("Работа — в двух местах:", "такты 3–5 и 12–14, оба — правой рукой."), (Work(two, 20, 20, words: Words.Russian).Head, Work(two, 20, 20, words: Words.Russian).Text));

        PieceWork smaller = Work(With(Calm(12), 3, Sixteenth, s_run), 12, 12);
        Assert.Equal((WorkVerdict.Smaller, "No big work places:", "only 1 smaller one, bar 3."), (smaller.Verdict, smaller.Head, smaller.Text));

        PieceWork even = Work(Calm(12), 12, 12);
        Assert.Equal((WorkVerdict.Even, "An even piece:"), (even.Verdict, even.Head));
        Assert.Equal("прыжков, быстрых мест, перемещений руки дальше полутора октав за такт, плотных аккордов и разного деления доли нет.", Work(Calm(12), 12, 12, words: Words.Russian).Text);
        Assert.Equal("12 new bars of 12", even.Memo);
    }

    [Fact]
    public void Notes_heard_in_a_recording_never_count_repeats_and_say_so()
    {
        // Half the bars repeat, but the notes were heard: no «less», no repeats in the memo, the caveat said.
        List<Note> notes = With(With(With(Calm(16), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run);
        Assert.Equal(WorkVerdict.Less, Work(notes, 16, 4).Verdict);

        PieceWork heard = Work(notes, 16, 4, heard: true);

        Assert.Equal((WorkVerdict.One, false), (heard.Verdict, heard.RepeatsCounted));
        Assert.Equal("Work: bars 3–5", heard.Memo);
        Assert.Equal(["The notes were heard in a recording, so repeats are not counted here."], heard.Caveats);
        Assert.StartsWith("Repeats are not counted", heard.Basis[heard.Basis.IndexOf("Repeats", StringComparison.Ordinal)..]);
        Assert.Equal(["Ноты услышаны в записи: повторы здесь не считаем."], Work(notes, 16, 4, heard: true, words: Words.Russian).Caveats);
    }

    [Fact]
    public void A_place_on_guessed_hands_or_on_notes_still_to_check_says_so_and_a_short_piece_has_no_strip()
    {
        List<Note> guessed = [.. With(With(With(Calm(12), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run).Select(note => note with { Hand = null })];
        PieceWork work = Work(guessed, 12, 12);
        Assert.True(Assert.Single(work.Main).Inferred);
        Assert.Equal(["The hands were worked out by the app: check them."], work.Caveats);

        // Recognised notes in bar 4 with an open flag: the place says which bar is still to check.
        List<Note> scanned = [.. With(With(With(Calm(12), 3, Sixteenth, s_run), 4, Sixteenth, s_run), 5, Sixteenth, s_run).Select(note => note with { Attribution = Attribution.Detected(0.9) })];
        PieceDna map = Map(12, 12) with { Work = Work(scanned, 12, 12) };
        PieceDna doubted = NoteDoubt.Of(scanned, MeterMap.Default, [4]).On(map);
        Assert.Equal("The notes in bar 4 are still to check.", Assert.Single(doubted.Work!.Places).Doubt);
        Assert.Equal("Ноты в такте 4 ещё не проверены.", Assert.Single(NoteDoubt.Of(scanned, MeterMap.Default, [4], Words.Russian).On(map).Work!.Places).Doubt);
        Assert.Null(Assert.Single(NoteDoubt.Of(scanned, MeterMap.Default, [9]).On(map).Work!.Places).Doubt);

        Assert.Null(PieceWork.Of(Map(7, 7), Calm(7), MeterMap.Default, Allegro, OwnPhrases.None, heard: false, default));
    }

    /// <summary>The left hand's notes in bar <paramref name="bar"/> (from 1) replaced by <paramref name="chords"/>, one each <paramref name="step"/> ticks.</summary>
    private static List<Note> WithLeft(List<Note> notes, int bar, long step, params int[][] chords)
    {
        long start = (bar - 1) * Bar;
        List<Note> kept = [.. notes.Where(note => note.Hand?.Value != Hand.Left || note.Span.Onset.Value < start || note.Span.Onset.Value >= start + Bar)];
        kept.AddRange(chords.SelectMany((chord, i) => chord.Select(pitch => N(pitch, start + (i * step), step, Hand.Left))));
        return kept;
    }

    [Fact]
    public void Three_chords_of_four_notes_or_wider_than_an_octave_in_one_hand_are_dense_and_two_or_an_octave_are_not()
    {
        WorkEvent dense = Assert.Single(Assert.Single(WorkPlaces.Of(WithLeft(Calm(6), 2, Quarter, [36, 40, 43, 48], [36, 40, 43, 48], [35, 41, 43, 47]), MeterMap.Default, Allegro)).Events);
        Assert.Equal((WorkKind.Dense, Hand.Left, 2, 2, 1, 12), (dense.Kind, dense.Hand, dense.FirstBar, dense.LastBar, dense.Count, dense.Size));
        List<Note> fours = WithLeft(Calm(6), 2, Quarter, [36, 40, 43, 48], [36, 40, 43, 48], [35, 41, 43, 47]);
        Assert.Equal("Левая играет аккорды от 4 нот", Assert.Single(PieceWork.SelectionFact(fours, StaffHands.Of(fours), MeterMap.Default, Allegro, OwnPhrases.None, figures: true, Words.Russian).Places).Label);
        Assert.Equal(WorkKind.Dense, Assert.Single(Assert.Single(WorkPlaces.Of(WithLeft(Calm(6), 2, Quarter, [48, 62], [48, 62], [48, 62]), MeterMap.Default, Allegro)).Events).Kind);
        List<Note> wide = WithLeft(Calm(6), 2, Quarter, [48, 62], [48, 62], [48, 62]);
        Assert.EndsWith("plays dense chords, the widest an octave and a major 2nd", Assert.Single(PieceWork.SelectionFact(wide, StaffHands.Of(wide), MeterMap.Default, Allegro, OwnPhrases.None, figures: true, Words.English).Places).Label);

        Assert.Empty(WorkPlaces.Of(WithLeft(Calm(6), 2, Quarter, [36, 40, 43, 48], [36, 40, 43, 48]), MeterMap.Default, Allegro));
        Assert.Empty(WorkPlaces.Of(WithLeft(Calm(6), 2, Quarter, [48, 60], [48, 60], [48, 60]), MeterMap.Default, Allegro));
    }

    [Fact]
    public void Triplets_in_one_hand_against_eighths_or_sixteenths_in_the_other_on_two_beats_are_cross_rhythm()
    {
        // Bar 2: triplet eighths in the right hand on beats 1–2, then quarters.
        const long Triplet = Quarter / 3;
        List<Note> triplets = With(Calm(6), 2, Triplet, 72, 71, 72, 74, 72, 71);
        triplets.AddRange([N(69, Bar + (2 * Quarter), Quarter), N(67, Bar + (3 * Quarter), Quarter)]);

        WorkEvent twos = Assert.Single(Assert.Single(WorkPlaces.Of(WithLeft(triplets, 2, Quarter / 2, [48], [55], [52], [55]), MeterMap.Default, Allegro)).Events);
        Assert.Equal((WorkKind.CrossRhythm, Hand.Right, 2, 2, 2), (twos.Kind, twos.Hand, twos.FirstBar, twos.LastBar, twos.Against));
        List<Note> threeTwo = WithLeft(triplets, 2, Quarter / 2, [48], [55], [52], [55]);
        Assert.Equal("Руки делят долю по-разному — три против двух, триоли в правой", Assert.Single(PieceWork.SelectionFact(threeTwo, StaffHands.Of(threeTwo), MeterMap.Default, Allegro, OwnPhrases.None, figures: true, Words.Russian).Places).Label);
        WorkEvent fours = Assert.Single(Assert.Single(WorkPlaces.Of(WithLeft(triplets, 2, Sixteenth, [48], [55], [52], [55], [48], [55], [52], [55]), MeterMap.Default, Andante)).Events);
        Assert.Equal((WorkKind.CrossRhythm, 4), (fours.Kind, fours.Against));

        // One beat of three against two is a passing figure, not a place to work on.
        Assert.Empty(WorkPlaces.Of(WithLeft(triplets, 2, Quarter / 2, [48], [55]), MeterMap.Default, Allegro));
    }

    [Fact]
    public void The_selections_places_of_work_are_named_by_the_musicians_own_names_three_at_most()
    {
        List<Note> runs = With(With(With(With(Calm(16), 2, Sixteenth, s_run), 6, Sixteenth, s_run), 10, Sixteenth, s_run), 14, Sixteenth, s_run);

        MotifFact work = PieceWork.SelectionFact(runs, StaffHands.Of(runs), MeterMap.Default, Allegro, s_theme, figures: true, Words.Russian);
        Assert.Equal((PieceWork.FactId, FactCertainty.Detected, 3), (work.Id, work.Certainty, work.Places.Count));
        Assert.Equal("Тема: правая бежит шестнадцатыми вверх и обратно, около 8 нот в секунду", work.Places[0].Label);
        Assert.Equal("Правая бежит шестнадцатыми вверх и обратно, около 8 нот в секунду", work.Places[2].Label);
        Assert.Equal("такт 2", work.Places[0].Bars);
        Assert.EndsWith(". И ещё 1 место поменьше.", work.Text);
        Assert.EndsWith(". And 1 more smaller place.", PieceWork.SelectionFact(runs, StaffHands.Of(runs), MeterMap.Default, Allegro, s_theme, figures: true, Words.English).Text);

        // A stride bass whose hands the app worked out: its jumps, named by their bars, and the doubt said.
        List<Note> guessed = [.. Calm(4).Where(static note => note.Hand?.Value == Hand.Right)];
        guessed.AddRange(Enumerable.Range(0, 8).SelectMany(i => (i % 2 == 0 ? [36] : new[] { 48, 52, 55 }).Select(pitch => N(pitch, i * Quarter, Quarter, hand: null))));
        MotifFact jumps = PieceWork.SelectionFact(guessed, StaffHands.Of(guessed), MeterMap.Default, Allegro, OwnPhrases.None, figures: true, Words.Russian);
        Assert.Equal((FactCertainty.Inferred, "Левая рука: 7 прыжков, самый большой — на октаву и большую терцию", "такты 1–2"), (jumps.Certainty, Assert.Single(jumps.Places).Label, jumps.Places[0].Bars));
        Assert.EndsWith("Руки определены приложением, проверьте.", jumps.Basis);

        // With none, the honest line: never a guess at what is hard.
        Assert.Equal("Быстрых пробегов, прыжков и плотных аккордов здесь нет: всё складывается из рисунков рук.", PieceWork.SelectionFact(Calm(4), StaffHands.Of(Calm(4)), MeterMap.Default, Allegro, s_theme, figures: true, Words.Russian).Text);
        Assert.Equal("No fast runs, jumps or dense chords here.", PieceWork.SelectionFact(Calm(4), StaffHands.Of(Calm(4)), MeterMap.Default, Allegro, s_theme, figures: false, Words.English).Text);
    }

    private static JsonObject FurElise(string language)
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        JsonNode opened = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), $$"""{"language":"{{language}}"}"""))!;
        Facade.FacadePhrases.Mark(facade, opened["piece"]!.GetValue<int>(), Phrased.FurElise);
        return JsonNode.Parse(facade.Call(opened["piece"]!.GetValue<int>(), "dna", null))!["work"]!.AsObject();
    }
}