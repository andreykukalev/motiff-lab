using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Tests.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>The fingering's hands are the ones the score's staves show, over the whole piece (decision record 0039).</summary>
public class StaffHandsTests
{
    private const long Eighth = FingeringFixtures.Eighth;

    private static Note At(string id, int pitch, int index, int track = 0) => NotationParts.Note(id, pitch, index * Eighth, Eighth, track);

    private static Hand HandOf(FingeringSuggestion suggestion, string id) =>
        suggestion.Strategies[0].Hands.Single(hand => hand.Fingers.ContainsKey(id)).Hand;

    [Fact]
    public void A_melody_track_of_a_two_track_midi_stays_the_right_hands_below_middle_C()
    {
        Note[] notes = [At("m0", 72, 0), At("m1", 57, 1), At("m2", 74, 2), At("b0", 40, 0, track: 1), At("b1", 43, 1, track: 1), At("b2", 45, 2, track: 1)];

        FingeringSuggestion suggestion = FingeringSuggestion.Of(notes, new Dictionary<string, int>(), HandSize.Medium, [], [], [PianoStrategy.FewerShifts]);

        Assert.Equal(Hand.Right, HandOf(suggestion, "m1"));
        Assert.Equal(Hand.Left, HandOf(suggestion, "b0"));
    }

    [Fact]
    public void A_passage_of_a_one_track_piece_over_both_clefs_splits_at_middle_C_as_its_staves()
    {
        Note[] piece = [At("n0", 40, 0), At("n1", 45, 1), At("n2", 57, 2), At("n3", 62, 3), At("n4", 64, 4), At("n5", 76, 5)];
        Note[] passage = piece[2..5];

        FingeringSuggestion suggestion = FingeringSuggestion.Of(passage, new Dictionary<string, int>(), HandSize.Medium, [], [], [PianoStrategy.FewerShifts], piece: piece);
        GeneratedNotation notation = NotationGenerator.Generate(piece, MeterMap.Default, [], new Tick(6 * Eighth), fingers: new Dictionary<string, WrittenFinger> { ["n2"] = new(2, Suggested: true) });

        Assert.Equal(Hand.Left, HandOf(suggestion, "n2"));
        Assert.Equal(Hand.Right, HandOf(suggestion, "n3"));
        Assert.Contains("""<fing xml:id="fing-n2" startid="#n2" staff="2" place="below" type="suggested">2</fing>""", notation.Mei, StringComparison.Ordinal);
    }
}