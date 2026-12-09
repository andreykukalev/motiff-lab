using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Guitar.GuitarFixtures;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>
/// The left hand's fingers of a guitar version (version 1.10, decision record 0038 section 9): from the hand's position the
/// engine's places allow, first finger at the position, an open string none (0).
/// </summary>
public class GuitarFingeringTests
{
    private const long Eighth = Quarter / 2;

    /// <summary>Notes one after another, an eighth each, at the places given (string, fret).</summary>
    private static FrettedNote[] Line(params (int String, int Fret)[] places) =>
        [.. places.Select((place, index) => Fretted($"n{index}", index * Eighth, Eighth, place.String, place.Fret))];

    private static FrettedNote Fretted(string id, long onset, long duration, int @string, int fret, GuitarVoice voice = GuitarVoice.Melody) =>
        new(new GuitarNote(N(id, 40 + fret + (6 - @string) * 5, onset, duration), voice, 0), new FretPosition(@string, fret), []);

    private static int[] Fingers(GuitarFingering fingering, FrettedNote[] notes) => [.. notes.Select(note => fingering.Fingers[note.Note.Id])];

    [Fact]
    public void An_open_position_phrase_takes_the_finger_of_its_fret_and_open_strings_none()
    {
        // C major in the first position: C D E F G A B C.
        FrettedNote[] scale = Line((5, 3), (4, 0), (4, 2), (4, 3), (3, 0), (3, 2), (2, 0), (2, 1));

        GuitarFingering fingering = GuitarFingering.Of(scale);

        Assert.Equal([3, 0, 2, 3, 0, 2, 0, 1], Fingers(fingering, scale));
        Assert.Equal([new HandPosition(Tick.Zero, 1)], fingering.Positions);
    }

    [Fact]
    public void A_higher_position_phrase_takes_the_fret_less_the_position_and_one()
    {
        // A minor pentatonic in the fifth position.
        FrettedNote[] pentatonic = Line((6, 5), (6, 8), (5, 5), (5, 7), (4, 5), (4, 7), (3, 5), (3, 7), (2, 5), (2, 8), (1, 5), (1, 8));

        GuitarFingering fingering = GuitarFingering.Of(pentatonic);

        HandPosition position = Assert.Single(fingering.Positions);
        Assert.Equal(5, position.Fret);
        Assert.All(pentatonic, note => Assert.Equal(note.Position.Fret - position.Fret + 1, fingering.Fingers[note.Note.Id]));
        Assert.Equal([1, 4, 1, 3, 1, 3, 1, 3, 1, 4, 1, 4], Fingers(fingering, pentatonic));
    }

    [Fact]
    public void The_hand_moves_only_where_it_must_its_first_finger_to_the_lowest_fret_it_then_plays()
    {
        // The first position, an open string (the hand stays), then the 7th and 9th frets: the hand moves once, to the 7th.
        FrettedNote[] line = Line((2, 1), (2, 3), (1, 0), (1, 3), (1, 7), (1, 9), (1, 8));

        GuitarFingering fingering = GuitarFingering.Of(line);

        Assert.Equal([new HandPosition(Tick.Zero, 1), new HandPosition(new Tick(4 * Eighth), 7)], fingering.Positions);
        Assert.Equal([1, 3, 0, 3, 1, 3, 2], Fingers(fingering, line));
    }

    [Fact]
    public void A_stretch_beyond_four_frets_takes_the_fourth_finger_and_a_barre_one_finger()
    {
        FrettedNote[] stretch = [Fretted("low", 0, Quarter, 2, 1), Fretted("high", 0, Quarter, 1, 5)];
        FrettedNote[] barre = [Fretted("b1", 0, Quarter, 1, 5), Fretted("b2", 0, Quarter, 2, 5), Fretted("top", 0, Quarter, 3, 7)];

        Assert.Equal([1, 4], Fingers(GuitarFingering.Of(stretch), stretch));
        Assert.Equal([1, 1, 3], Fingers(GuitarFingering.Of(barre), barre));
    }

    [Fact]
    public void A_held_note_keeps_its_finger_and_a_note_struck_above_it_takes_a_higher_one()
    {
        // The bass held on the 3rd fret, struck in the first position; the melody then climbs to the 6th fret over it.
        FrettedNote bass = Fretted("bass", 0, 4 * Eighth, 5, 3, GuitarVoice.Bass);
        FrettedNote[] melody = Line((2, 1), (2, 3), (1, 5), (1, 6));
        FrettedNote[] notes = [bass, .. melody];

        GuitarFingering fingering = GuitarFingering.Of(notes);

        Assert.Equal(3, fingering.Fingers["bass"]);
        // At the 6th fret the hand's first finger must be at the 3rd: the bass keeps the 3rd finger, the 6th takes the 4th.
        Assert.Equal(4, fingering.Fingers["n3"]);
        Assert.Equal([3, 1, 3], [fingering.Fingers["bass"], fingering.Fingers["n0"], fingering.Fingers["n1"]]);
    }

    [Fact]
    public void Where_the_hand_must_move_under_a_held_bass_it_moves_where_the_bass_was_struck()
    {
        // The 9th fret puts the hand at the 6th; the bass struck on the 6th is held over the 4th fret, which the 6th
        // position does not reach: the hand moves to the 4th as the bass is struck, so the bass takes the 3rd finger.
        FrettedNote[] notes =
        [
            Fretted("m0", 0, Eighth, 1, 9),
            Fretted("bass", Eighth, 2 * Eighth, 5, 6, GuitarVoice.Bass),
            Fretted("open", Eighth, Eighth, 1, 0),
            Fretted("m2", 2 * Eighth, Eighth, 2, 4),
        ];

        GuitarFingering fingering = GuitarFingering.Of(notes);

        Assert.Equal([new HandPosition(Tick.Zero, 6), new HandPosition(new Tick(Eighth), 4)], fingering.Positions);
        Assert.Equal([4, 3, 0, 1], Fingers(fingering, notes));
    }

    [Fact]
    public void Where_no_position_holds_a_held_note_it_changes_finger_as_little_as_the_order_needs()
    {
        // The 5th and 8th frets at once, the 8th held while the 9th is struck: no position reaches all three, and the 8th
        // cannot keep the fourth finger under the 9th: it takes the third from the start, the 9th the fourth.
        FrettedNote[] notes = [Fretted("low", 0, Eighth, 3, 5), Fretted("held", 0, 2 * Eighth, 2, 8), Fretted("top", Eighth, Eighth, 1, 9)];

        Assert.Equal([1, 3, 4], Fingers(GuitarFingering.Of(notes), notes));
    }

    [Theory]
    [MemberData(nameof(GuitarVersionTests.Requests), MemberType = typeof(GuitarVersionTests))]
    public void At_every_onset_of_fur_elise_a_higher_fret_takes_a_higher_finger_held_notes_too(string level, string strategy)
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(Enum.Parse<GuitarLevel>(level), null, Enum.Parse<FingeringStrategy>(strategy)));
        IReadOnlyDictionary<string, int> fingers = version.Fingering().Fingers;

        string[] clashes = [.. version.Notes.Select(static note => note.Note.Span.Onset).Distinct().SelectMany(at =>
        {
            FrettedNote[] sounding = [.. version.Notes
                .Where(note => note.Position.Fret > 0 && (note.Note.Span.Onset == at || (note.Note.Span.Onset < at && at < note.Note.Span.End)))
                .OrderBy(static note => note.Position.Fret)];
            return sounding.Zip(sounding.Skip(1))
                .Where(pair => pair.First.Position.Fret < pair.Second.Position.Fret && fingers[pair.First.Note.Id] >= fingers[pair.Second.Note.Id])
                .Select(pair => $"{at.Value}: {pair.First.Note.Id} fret {pair.First.Position.Fret} finger {fingers[pair.First.Note.Id]}, {pair.Second.Note.Id} fret {pair.Second.Position.Fret} finger {fingers[pair.Second.Note.Id]}");
        })];

        Assert.Empty(clashes);
    }

    [Fact]
    public void Fur_elises_bass_held_in_bar_36_is_fingered_in_the_position_the_hand_moves_to()
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(GuitarLevel.MelodyAndBass, null, FingeringStrategy.Comfortable));
        GuitarFingering fingering = version.Fingering();

        // The bass G♯ on the 4th fret of string 6, struck at 25200 and held to 25920, under the melody on the 4th and 6th
        // frets: the hand is at the 3rd from the bass on. (Until v1.19 the example was a D♯ held in bars 15–16, the bass of an
        // «Emaj7» the chord finder no longer reads: the E–D♯ there is a neighbour note's turn, E-hmap-1.)
        Assert.Contains(new HandPosition(new Tick(25200), 3), fingering.Positions);
        Assert.Equal(new FretPosition(6, 4), version.Notes.Single(note => note.Note.Id == "n_0328").Position);
        Assert.Equal(2, fingering.Fingers["n_0328"]);
        Assert.All(version.Notes.Where(note => note.Note.Span.Onset.Value is > 25200 and < 25920 && note.Position.Fret > 0), note =>
            Assert.Equal(note.Position.Fret - 3 + 1, fingering.Fingers[note.Note.Id]));
    }

    [Theory]
    [MemberData(nameof(GuitarVersionTests.Requests), MemberType = typeof(GuitarVersionTests))]
    public void Every_note_of_fur_elise_has_a_finger_within_the_hand_and_open_strings_none(string level, string strategy)
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(Enum.Parse<GuitarLevel>(level), null, Enum.Parse<FingeringStrategy>(strategy)));

        GuitarFingering fingering = version.Fingering();

        Assert.Equal(version.Notes.Count, fingering.Fingers.Count);
        Assert.All(version.Notes, note => Assert.Equal(note.Position.Fret == 0, fingering.Fingers[note.Note.Id] == 0));
        Assert.All(fingering.Fingers.Values, finger => Assert.InRange(finger, 0, 4));
        Assert.Equal(fingering.Fingers, version.Fingering().Fingers);
        // Within the span the hand covers, a finger is the fret less the position and one, where no fretted note is held
        // over the onset (a held note keeps the finger it was struck with, and the notes around it give way).
        bool HeldOver(FrettedNote note) => version.Notes.Any(other => other.Position.Fret > 0 && other.Note.Span.Onset < note.Note.Span.Onset && note.Note.Span.Onset < other.Note.Span.End);
        Assert.All(version.Notes.Where(note => note.Position.Fret > 0 && !HeldOver(note)), note =>
        {
            int position = fingering.Positions.Last(each => each.At <= note.Note.Span.Onset).Fret;
            if (note.Position.Fret - position < Fretboard.MaxFingers)
            {
                Assert.Equal(note.Position.Fret - position + 1, fingering.Fingers[note.Note.Id]);
            }
        });
    }

    [Fact]
    public void Fur_elises_opening_is_fingered_in_the_first_position_d_sharp_with_the_fourth()
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, GuitarRequest.Melody);
        GuitarFingering fingering = version.Fingering();

        FrettedNote[] opening = [.. version.Notes.Where(note => FurElise.Meter.BarAt(note.Note.Span.Onset).Number <= 8)];

        Assert.All(opening, note => Assert.Equal(note.Position.Fret, fingering.Fingers[note.Note.Id]));
        Assert.Equal(4, fingering.Fingers[opening[1].Note.Id]);
        Assert.Equal(1, fingering.Positions[0].Fret);
    }

    [Fact]
    public void The_positions_fact_tells_the_moves_by_bar_in_russian_and_english_only_with_the_fingers()
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, GuitarRequest.Melody);
        GuitarFingering fingering = version.Fingering();
        int moves = fingering.Positions.Count - 1;

        PlacedFact english = Assert.Single(version.Facts(FurElise.Meter, Words.English, fingering), fact => fact.Id == "guitar.positions");
        PlacedFact russian = Assert.Single(version.Facts(FurElise.Meter, Words.Russian, fingering), fact => fact.Id == "guitar.positions");

        Assert.True(moves > 0);
        Assert.StartsWith($"The left hand changes position {Words.English.Times(moves)} in bars ", english.Text, StringComparison.Ordinal);
        Assert.StartsWith($"Левая рука меняет позицию {Words.Russian.Times(moves)} в тактах ", russian.Text, StringComparison.Ordinal);
        Assert.Contains($"from fret 1 to fret {fingering.Positions.Max(position => position.Fret)}.", english.Text, StringComparison.Ordinal);
        Assert.Equal(moves, english.Places.Count);
        Assert.DoesNotContain(version.Facts(FurElise.Meter, Words.English), fact => fact.Id == "guitar.positions");
    }

    [Fact]
    public void A_hand_that_never_moves_is_said_to_stay()
    {
        GuitarVersion version = GuitarVersion.Of([.. Line((2, 1), (2, 3), (1, 1)).Select(note => note.Note)], FurElise.Meter, MusicalKey.CMajor, GuitarRequest.Melody);

        PlacedFact fact = Assert.Single(version.Facts(FurElise.Meter, Words.Russian, version.Fingering()), each => each.Id == "guitar.positions");

        Assert.StartsWith("Левая рука не меняет позицию: первый палец на ", fact.Text, StringComparison.Ordinal);
    }
}