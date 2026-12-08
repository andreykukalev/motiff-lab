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

    private static string Name(Note note) => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Syllables);

    private static MotifFact? Contour(Words w, params int[] pitches) =>
        LineContour.Fact([.. pitches.Select((pitch, i) => Note($"n{i}", pitch, i))], s_meter, w.IsRussian ? Name : static note => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Letters), w);

    [Fact]
    public void The_line_is_said_by_its_direction_its_steps_or_leaps_and_its_peak()
    {
        // Up by step to G in bar 2, then down by leaps.
        MotifFact fact = Contour(Words.Russian, 60, 62, 64, 65, 67, 60, 55, 52)!;
        Assert.Equal((LineContour.FactId, FactLens.Melody, FactCertainty.Detected), (fact.Id, fact.Lens, fact.Certainty));
        Assert.Equal("Сначала вверх шагами, потом вниз скачками. Вершина — соль¹, такт 2.", fact.Text);
        Assert.Equal("First up by step, then down by leaps. Its peak: G4, bar 2.", Contour(Words.English, 60, 62, 64, 65, 67, 60, 55, 52)!.Text);
        Assert.Empty(fact.Places); // nothing ringed on the notes the hint is for

        Assert.Equal("Идёт вниз шагами. Начинается с вершины — соль¹.", Contour(Words.Russian, 67, 65, 64, 62)!.Text);
        Assert.Equal("Идёт вверх шагами и скачками, волнами. Вершина — в конце, до².", Contour(Words.Russian, 60, 64, 62, 67, 65, 72)!.Text);
    }

    [Fact]
    public void A_repeated_note_is_one_pitch_and_a_single_note_is_no_line()
    {
        Assert.Equal("Стоит на одной ноте — ля¹.", Contour(Words.Russian, 69, 69, 69)!.Text);
        Assert.Equal("Идёт вверх шагами. Вершина — в конце, ре¹.", Contour(Words.Russian, 60, 60, 62)!.Text);
        Assert.Null(Contour(Words.Russian, 60));
    }

    [Fact]
    public void Notes_sounding_together_are_read_by_their_top_line_and_say_it_is_inferred()
    {
        Note[] chords = [Note("a", 60, 0), Note("b", 64, 0), Note("c", 62, 1), Note("d", 67, 1), Note("e", 60, 2), Note("f", 65, 2)];
        MotifFact fact = LineContour.Fact(chords, s_meter, Name, Words.Russian)!;
        Assert.Equal(FactCertainty.Inferred, fact.Certainty);
        Assert.Equal("Сначала вверх скачками, потом вниз шагами. Вершина — соль¹, такт 1.", fact.Text);
    }

    [Fact]
    public void Each_hand_starts_on_its_own_first_note_as_playback_plays_the_hands()
    {
        Note[] notes = [Note("r1", 76, 1, Hand.Right), Note("r2", 72, 1, Hand.Right), Note("l1", 45, 0, Hand.Left), Note("l2", 57, 0, Hand.Left), Note("r3", 74, 2, Hand.Right)];
        MotifFact fact = TryFirstHints.FirstNotes(notes, Name, Words.Russian);

        Assert.Equal((TryFirstHints.FirstNotesId, FactCertainty.Detected), (fact.Id, fact.Certainty));
        Assert.Equal("Правая — с ми², левая — с Ля.", fact.Text);
        Assert.Equal([["r1"], ["l1"]], fact.Places.Select(static place => place.NoteIds));
        Assert.Equal(["правая: ми²", "левая: Ля"], fact.Places.Select(static place => place.Label));
        Assert.Equal("Right hand: E5; left hand: A2.", TryFirstHints.FirstNotes(notes, static note => NoteNames.Name(note.Pitch.MidiNumber, 0, NoteNaming.Letters), Words.English).Text);
    }

    [Fact]
    public void Notes_with_no_hand_start_on_one_note_and_guessed_hands_say_so()
    {
        MotifFact one = TryFirstHints.FirstNotes([Note("a", 64, 0), Note("b", 60, 0), Note("c", 62, 1)], Name, Words.Russian);
        Assert.Equal("Первая нота — ми¹.", one.Text);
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

        MotifFact[] hints = [.. TryFirstHints.Of(notes, selection, s_meter, map, NoteNaming.Syllables, Words.Russian)];
        MotifFact key = hints.Single(static hint => hint.Id == TryFirstHints.KeyId);
        Assert.Equal(("Ля минор. Дом — ля; отрывок заканчивается дома, на ля.", FactCertainty.Inferred), (key.Text, key.Certainty));
        Assert.Equal("Am → E → Am · T → D → T.", hints.Single(static hint => hint.Id == TryFirstHints.ChordsId).Text);

        // The file gives no key (MIDI, a recording): it is said as likely, and marked uncertain.
        PieceDna guessed = map with { Keys = [map.Keys[0] with { ModeInferred = false, KeyInferred = true }] };
        MotifFact likely = TryFirstHints.Of(notes, selection, s_meter, guessed, NoteNaming.Syllables, Words.Russian).Single(static hint => hint.Id == TryFirstHints.KeyId);
        Assert.Equal(("Похоже, ля минор. Дом — ля; отрывок заканчивается дома, на ля.", FactCertainty.Uncertain), (likely.Text, likely.Certainty));

        // No key in the lane and no clear chord: neither hint.
        PieceDna bare = Map([], "Am?", "-", "E?") with { Keys = [] };
        Assert.Equal([LineContour.FactId, TryFirstHints.FirstNotesId], TryFirstHints.Of(notes, selection, s_meter, bare, NoteNaming.Syllables, Words.Russian).Select(static hint => hint.Id));
    }

    [Fact]
    public void Fur_Elises_opening_gets_every_hint_in_the_key_shown()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru"}"""))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", """{"bars":{"first":2,"last":6}}""");

        JsonArray hints = JsonNode.Parse(facade.Call(piece, "understand", null))!["tryFirst"]!.AsArray();

        Assert.Equal(
            [LineContour.FactId, TryFirstHints.FirstNotesId, TryFirstHints.KeyId, TryFirstHints.ChordsId],
            hints.Select(static hint => hint!["id"]!.GetValue<string>()));
        Assert.Equal("Правая — с ля¹, левая — с Ля.", hints[1]!["text"]!.GetValue<string>());
        Assert.Equal(["n_0010"], hints[1]!["places"]![0]!["noteIds"]!.AsArray().Select(static id => id!.GetValue<string>()));
        Assert.Equal("Ля минор. Дом — ля; отрывок заканчивается дома, на ля.", hints[2]!["text"]!.GetValue<string>());
        Assert.Equal("Am → E → Am · T → D → T.", hints[3]!["text"]!.GetValue<string>());

        // In another key the names are the key shown's; with "naming" the roll's letters.
        JsonArray moved = JsonNode.Parse(facade.Call(piece, "understand", """{"semitones":2,"naming":"letters"}"""))!["tryFirst"]!.AsArray();
        Assert.Equal("Правая — с B4, левая — с B2.", moved[1]!["text"]!.GetValue<string>());
        Assert.StartsWith("Си минор. Дом — B;", moved[2]!["text"]!.GetValue<string>());
        Assert.StartsWith("Bm → F♯ → Bm", moved[3]!["text"]!.GetValue<string>());
    }
}
