using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The reference notes of a place (2.0 stage 3, brief 4.5.9, <see cref="ReadingAnchors"/>): the first note of the place
/// in each hand, the note a hand lands on after a jump, the notes on ledger lines, and nothing else.
/// </summary>
public class ReadingAnchorsTests
{
    private const long Quarter = 480;

    private static int s_id;

    private static Note N(int pitch, long onset, Hand hand) => new()
    {
        Id = $"a{Interlocked.Increment(ref s_id):D4}",
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), Quarter),
        Velocity = 80,
        Track = 0,
        Hand = new Attributed<Hand>(hand, Attribution.Imported),
        Attribution = Attribution.Imported,
    };

    private static IReadOnlyList<ReadingAnchor> Anchors(params Note[] notes) =>
        ReadingAnchors.Of(notes, StaffHands.Of(notes), MeterMap.Default, static note => PitchSpeller.Spell(note.Pitch.MidiNumber, 0));

    [Fact]
    public void The_first_note_of_each_hand_is_one_and_the_notes_read_from_it_are_not()
    {
        // The right hand G4 A4 B4 on its staff, the left C3 D3 on its own: only the two first notes.
        Note[] notes = [N(67, 0, Hand.Right), N(69, Quarter, Hand.Right), N(71, 2 * Quarter, Hand.Right), N(48, 0, Hand.Left), N(50, Quarter, Hand.Left)];

        IReadOnlyList<ReadingAnchor> anchors = Anchors(notes);

        Assert.Equal([notes[3].Id, notes[0].Id], anchors.Select(static anchor => anchor.Note.Id));
        Assert.Equal([Hand.Left, Hand.Right], anchors.Select(static anchor => anchor.Hand));
        Assert.All(anchors, static anchor => Assert.Equal([AnchorReason.First], anchor.Reasons));
    }

    [Fact]
    public void Of_a_chord_the_hands_outer_note_is_named()
    {
        Note[] notes = [N(64, 0, Hand.Right), N(67, 0, Hand.Right), N(72, 0, Hand.Right), N(48, 0, Hand.Left), N(52, 0, Hand.Left), N(55, 0, Hand.Left)];

        Assert.Equal([notes[3].Id, notes[2].Id], Anchors(notes).Select(static anchor => anchor.Note.Id));
    }

    [Fact]
    public void A_place_of_one_hand_names_that_hand_alone()
    {
        Note[] notes = [N(67, 0, Hand.Right), N(69, Quarter, Hand.Right)];

        ReadingAnchor anchor = Assert.Single(Anchors(notes));
        Assert.Equal((notes[0].Id, Hand.Right), (anchor.Note.Id, anchor.Hand));
    }

    [Fact]
    public void The_note_a_hand_lands_on_after_a_jump_is_one_by_the_rule_of_the_hand_leaps()
    {
        // The left hand's stride: C3, then the chord G3 B3 D4 within a beat, more than an octave from it together.
        Note[] stride = [N(48, 0, Hand.Left), N(55, Quarter, Hand.Left), N(59, Quarter, Hand.Left), N(74, Quarter, Hand.Left)];
        Assert.Single(HandLeaps.Places(stride, StaffHands.Of(stride), MeterMap.Default));

        IReadOnlyList<ReadingAnchor> anchors = Anchors(stride);

        ReadingAnchor landing = Assert.Single(anchors, static anchor => anchor.Reasons.Contains(AnchorReason.Leap));
        Assert.Equal(stride[1].Id, landing.Note.Id);

        // A seventh up is a step for the eye, not a jump of the hand: no name.
        Note[] seventh = [N(60, 0, Hand.Right), N(71, Quarter, Hand.Right)];
        Assert.DoesNotContain(Anchors(seventh), static anchor => anchor.Reasons.Contains(AnchorReason.Leap));
    }

    [Theory]
    [InlineData(Hand.Right, 60, true)] // middle C, a line below the treble staff
    [InlineData(Hand.Right, 62, false)] // D4 hangs under the bottom line
    [InlineData(Hand.Right, 79, false)] // G5 sits on the top line
    [InlineData(Hand.Right, 81, true)] // A5, a line above
    [InlineData(Hand.Left, 60, true)] // middle C, a line above the bass staff
    [InlineData(Hand.Left, 59, false)] // B3 sits on the top line
    [InlineData(Hand.Left, 41, false)] // F2 hangs under the bottom line
    [InlineData(Hand.Left, 40, true)] // E2, a line below
    public void A_note_on_ledger_lines_is_one_by_its_hands_staff(Hand hand, int pitch, bool ledger)
    {
        // After a first note on the staff, so the note is not named as the first.
        Note[] notes = [N(hand == Hand.Right ? 71 : 50, 0, hand), N(pitch, Quarter, hand)];

        Assert.Equal(ledger, Anchors(notes).Any(anchor => anchor.Note.Id == notes[1].Id && anchor.Reasons.SequenceEqual([AnchorReason.Ledger])));
    }

    [Fact]
    public void Of_a_chord_off_the_staff_the_note_farthest_from_it_is_named_and_a_note_has_each_reason_once()
    {
        // The place starts on A5 C6 E6, all above the treble staff: the top one, first and on ledger lines.
        Note[] notes = [N(81, 0, Hand.Right), N(84, 0, Hand.Right), N(88, 0, Hand.Right)];

        ReadingAnchor anchor = Assert.Single(Anchors(notes));
        Assert.Equal(notes[2].Id, anchor.Note.Id);
        Assert.Equal([AnchorReason.First, AnchorReason.Ledger], anchor.Reasons);
    }

    [Fact]
    public void The_spelling_decides_the_line_a_note_stands_on()
    {
        // B♯3 sounds as middle C and is written under the ledger line, C4 on it.
        Note[] notes = [N(71, 0, Hand.Right), N(60, Quarter, Hand.Right)];
        IReadOnlyList<ReadingAnchor> sharp = ReadingAnchors.Of(notes, StaffHands.Of(notes), MeterMap.Default, static note => note.Pitch.MidiNumber == 60 ? new SpelledPitch(6, 1, 3) : PitchSpeller.Spell(note.Pitch.MidiNumber, 0));

        Assert.Contains(sharp, anchor => anchor.Note.Id == notes[1].Id && anchor.Reasons.Contains(AnchorReason.Ledger));
        Assert.Empty(ReadingAnchors.Of([], new Dictionary<string, Hand>(), MeterMap.Default, static note => PitchSpeller.Spell(note.Pitch.MidiNumber, 0)));
    }
}