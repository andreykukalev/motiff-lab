using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.ChordProgressionsTests;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The hints of «Сам» music-core words (v1.18 plan item 4, <see cref="TryFirstHints"/>, <see cref="LineContour"/>): where the
/// top line goes, the first note of each hand, the key of the place and its tonic, the chords as a move; none where it
/// cannot be said, never a guess.
/// </summary>
public class TryFirstHintsTests
{
    private const long Quarter = 480;

    private static readonly MeterMap s_meter = new([new MeterChange(Tick.Zero, new TimeSignature(4, 4))]);

    private static Note Note(string id, int pitch, int quarter, Hand? hand = null, Attribution? handFrom = null) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(quarter * Quarter), Quarter),
        Velocity = 80,
        Track = 0,
        Hand = hand is { } value ? new Attributed<Hand>(value, handFrom ?? Attribution.Imported) : null,
        Attribution = Attribution.Imported,
    };

    private static string Name(Note note) => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Syllables, octave: false);

    private static MotifFact? Contour(Words w, params int[] pitches) =>
        LineContour.Fact([.. pitches.Select((pitch, i) => Note($"n{i}", pitch, i))], s_meter, w.Language == TextLanguage.Russian ? Name : static note => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Letters, octave: false), w);

    [Fact]
    public void The_line_is_said_by_its_direction_its_steps_or_leaps_and_its_peak()
    {
        // Up by step to G in bar 2, then down by leaps.
        MotifFact fact = Contour(Words.Russian, 60, 62, 64, 65, 67, 60, 55, 52)!;
        Assert.Equal((LineContour.FactId, FactLens.Melody, FactCertainty.Detected), (fact.Id, fact.Lens, fact.Certainty));
        Assert.Equal("Сначала вверх шагами, потом вниз скачками. Вершина — соль, такт 2.", fact.Text);
        Assert.Equal("First up by step, then down by leaps. Its peak: G, bar 2.", Contour(Words.English, 60, 62, 64, 65, 67, 60, 55, 52)!.Text);
        Assert.Empty(fact.Places); // nothing ringed on the notes the hint is for

        Assert.Equal("Идёт вниз шагами. Начинается с вершины — соль.", Contour(Words.Russian, 67, 65, 64, 62)!.Text);
        Assert.Equal("Идёт вверх шагами и скачками, волнами. Вершина — в конце, до.", Contour(Words.Russian, 60, 64, 62, 67, 65, 72)!.Text);
    }

    [Fact]
    public void A_repeated_note_is_one_pitch_and_a_single_note_is_no_line()
    {
        Assert.Equal("Стоит на одной ноте — ля.", Contour(Words.Russian, 69, 69, 69)!.Text);
        Assert.Equal("Идёт вверх шагами. Вершина — в конце, ре.", Contour(Words.Russian, 60, 60, 62)!.Text);
        Assert.Null(Contour(Words.Russian, 60));
    }

    [Fact]
    public void Notes_sounding_together_are_read_by_their_top_line_and_say_it_is_inferred()
    {
        Note[] chords = [Note("a", 60, 0), Note("b", 64, 0), Note("c", 62, 1), Note("d", 67, 1), Note("e", 60, 2), Note("f", 65, 2)];
        MotifFact fact = LineContour.Fact(chords, s_meter, Name, Words.Russian)!;
        Assert.Equal(FactCertainty.Inferred, fact.Certainty);
        Assert.Equal("Сначала вверх скачками, потом вниз шагами. Вершина — соль, такт 1.", fact.Text);
    }

    [Fact]
    public void Each_hand_starts_on_its_own_first_note_as_playback_plays_the_hands()
    {
        Note[] notes = [Note("r1", 76, 1, Hand.Right), Note("r2", 72, 1, Hand.Right), Note("l1", 45, 0, Hand.Left), Note("l2", 57, 0, Hand.Left), Note("r3", 74, 2, Hand.Right)];
        MotifFact fact = TryFirstHints.FirstNotes(notes, Name, Words.Russian);

        Assert.Equal((TryFirstHints.FirstNotesId, FactCertainty.Detected), (fact.Id, fact.Certainty));
        Assert.Equal("Правая — с ми, левая — с ля.", fact.Text);
        Assert.Equal([["r1"], ["l1"]], fact.Places.Select(static place => place.NoteIds));
        Assert.Equal(["правая: ми", "левая: ля"], fact.Places.Select(static place => place.Label));
        Assert.Equal("Right hand: E; left hand: A.", TryFirstHints.FirstNotes(notes, static note => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Letters, octave: false), Words.English).Text);
    }

    [Fact]
    public void Notes_with_no_hand_start_on_one_note_and_guessed_hands_say_so()
    {
        MotifFact one = TryFirstHints.FirstNotes([Note("a", 64, 0), Note("b", 60, 0), Note("c", 62, 1)], Name, Words.Russian);
        Assert.Equal("Первая нота — ми.", one.Text);
        Assert.Equal(["a"], one.Places.Single().NoteIds);

        MotifFact guessed = TryFirstHints.FirstNotes([Note("a", 64, 0, Hand.Right, Attribution.Inferred(0.7))], Name, Words.Russian);
        Assert.Equal(FactCertainty.Inferred, guessed.Certainty);
        Assert.EndsWith("Руки предположены приложением.", guessed.Basis);
    }

    [Fact]
    public void The_key_of_the_place_its_tonic_and_its_chords_come_from_the_map_and_nothing_is_guessed()
    {
        Note[] notes = [Note("a", 69, 0), Note("b", 64, 1), Note("c", 68, 4), Note("d", 57, 8)];
        var selection = new MotifSelection(new TickSpan(Tick.Zero, 3 * 4 * Quarter), 1, 3, SelectionFilter.All, [.. notes.Select(static note => note.Id)], false);
        PieceDna map = Map([], "Am", "E", "Am") with { Keys = [new DnaKey(new MusicalKey(0, KeyMode.Minor), new TickSpan(Tick.Zero, 3 * 4 * Quarter), 1, 3, ModeInferred: true)] };

        MotifFact[] hints = [.. TryFirstHints.Of(notes, selection, s_meter, map, NoteDoubt.None, Words.For("ru", "syllables"))];
        MotifFact key = hints.Single(static hint => hint.Id == TryFirstHints.KeyId);
        Assert.Equal(("Ля минор. Дом — ля; отрывок заканчивается дома, на ля.", FactCertainty.Inferred), (key.Text, key.Certainty));
        Assert.Equal("Am → E → Am · T → D → T.", hints.Single(static hint => hint.Id == TryFirstHints.ChordsId).Text);

        // The file gives no key (MIDI, a recording): it is said as likely, and marked uncertain.
        PieceDna guessed = map with { Keys = [map.Keys[0] with { ModeInferred = false, KeyInferred = true }] };
        MotifFact likely = TryFirstHints.Of(notes, selection, s_meter, guessed, NoteDoubt.None, Words.For("ru", "syllables")).Single(static hint => hint.Id == TryFirstHints.KeyId);
        Assert.Equal(("Похоже, ля минор. Дом — ля; отрывок заканчивается дома, на ля.", FactCertainty.Uncertain), (likely.Text, likely.Certainty));

        // No key in the lane and no clear chord: neither hint.
        PieceDna bare = Map([], "Am?", "-", "E?") with { Keys = [] };
        Assert.Equal([LineContour.FactId, TryFirstHints.FirstNotesId], TryFirstHints.Of(notes, selection, s_meter, bare, NoteDoubt.None, Words.For("ru", "syllables")).Select(static hint => hint.Id));
    }

    [Fact]
    public void A_hint_on_recognised_notes_to_check_names_their_bars_in_numerals_and_says_them_in_words()
    {
        // Three bars heard in a recording, some of them to check; the selection is the first bar, the key's stretch all three.
        Note[] notes = [.. new[] { Note("a", 69, 0), Note("b", 64, 1), Note("c", 68, 4), Note("d", 57, 8) }.Select(static note => note with { Attribution = Attribution.Detected(0.4) })];
        var bar = new TickSpan(Tick.Zero, 4 * Quarter);
        PieceDna map = Map([], "Am", "E", "Am") with { Keys = [new DnaKey(new MusicalKey(0, KeyMode.Minor), new TickSpan(Tick.Zero, 3 * 4 * Quarter), 1, 3, ModeInferred: true)] };
        MotifFact Key(NoteDoubt doubt, params string[] chosen) => TryFirstHints
            .Of([.. notes.Where(note => chosen.Contains(note.Id))], new MotifSelection(bar, 1, 1, SelectionFilter.All, chosen, false), s_meter, map, doubt, Words.For("ru", "syllables"))
            .Single(static hint => hint.Id == TryFirstHints.KeyId);

        MotifFact own = Key(NoteDoubt.Of(notes, s_meter, [1, 3], Words.Russian), "a", "b", "d");
        Assert.Equal(FactCertainty.Uncertain, own.Certainty);
        Assert.Equal("Опирается на распознанные ноты, которые ещё нужно проверить: 1., 3.", own.Doubt);
        Assert.Equal("Опирается на распознанные ноты, которые ещё нужно проверить: такты 1 и 3.", own.DoubtSpoken);

        MotifFact sure = Key(NoteDoubt.None, "a", "b");
        Assert.Equal((FactCertainty.Inferred, null, null), (sure.Certainty, sure.Doubt, sure.DoubtSpoken));

        // No note to check in the selection itself: the key still rests on those of its stretch.
        MotifFact stretch = Key(NoteDoubt.Of(notes, s_meter, [2, 3], Words.Russian), "a", "b");
        Assert.Equal((FactCertainty.Uncertain, "Опирается на распознанные ноты, которые ещё нужно проверить: 2–3."), (stretch.Certainty, stretch.Doubt));
        MotifFact english = NoteDoubt.Of(notes, s_meter, [1, 3]).OnScreen(sure, [1, 3], s_meter);
        Assert.Equal(("Rests on recognised notes still to check in 1. and 3.", "Rests on recognised notes still to check in bars 1 and 3."), (english.Doubt, english.DoubtSpoken));
    }

    [Fact]
    public void Fur_Elises_opening_gets_every_hint_in_the_key_shown()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru","naming":"syllables"}"""))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", """{"bars":{"first":2,"last":6}}""");

        JsonArray hints = JsonNode.Parse(facade.Call(piece, "understand", null))!["tryFirst"]!.AsArray();

        Assert.Equal(
            [LineContour.FactId, TryFirstHints.FirstNotesId, TryFirstHints.KeyId, TryFirstHints.ChordsId],
            hints.Select(static hint => hint!["id"]!.GetValue<string>()));
        Assert.Equal("Правая — с ля, левая — с ля.", hints[1]!["text"]!.GetValue<string>());
        Assert.Equal(["n_0010"], hints[1]!["places"]![0]!["noteIds"]!.AsArray().Select(static id => id!.GetValue<string>()));
        Assert.Equal("Ля минор. Дом — ля; отрывок заканчивается дома, на ля.", hints[2]!["text"]!.GetValue<string>());
        Assert.Equal("Am → E → Am · T → D → T.", hints[3]!["text"]!.GetValue<string>());

        // In another key the names are the key shown's; and letters as soon as they are chosen.
        facade.Call(piece, "language", """{"language":"ru","naming":"letters"}""");
        JsonArray moved = JsonNode.Parse(facade.Call(piece, "understand", """{"semitones":2}"""))!["tryFirst"]!.AsArray();
        Assert.Equal("Правая — с B, левая — с B.", moved[1]!["text"]!.GetValue<string>());
        Assert.StartsWith("Си минор. Дом — B;", moved[2]!["text"]!.GetValue<string>());
        Assert.StartsWith("Bm → F♯ → Bm", moved[3]!["text"]!.GetValue<string>());
    }
}