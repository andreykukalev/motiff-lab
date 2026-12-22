using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>Why a note is a reference note of a place (<see cref="ReadingAnchors"/>).</summary>
internal enum AnchorReason
{
    /// <summary>The first note of the place in its hand.</summary>
    First,

    /// <summary>The note the hand lands on after a jump (<see cref="HandLeaps"/>).</summary>
    Leap,

    /// <summary>A note on ledger lines, off its staff.</summary>
    Ledger,
}

/// <summary>A reference note: the note, the hand whose staff it is read on, and why it is one, each reason once.</summary>
internal sealed record ReadingAnchor(Note Note, Hand Hand, IReadOnlyList<AnchorReason> Reasons);

/// <summary>
/// The reference notes of a place (2.0 stage 3, brief 4.5.9, the criteria Andrei accepted on 13 December 2026): the few
/// notes whose names the app may write on the staff, from which the musician reads the rest. A note is one when it is
/// the first of the place in its hand, the one a hand lands on after a jump (<see cref="HandLeaps"/>' rule, the same as
/// the places of work: the hand's middle moves an octave or more), or stands on ledger lines. The fourth criterion,
/// the first note after a change of clef, names none: a staff of the score music-core writes keeps one clef throughout.
/// Of notes struck together one is named: the hand's outer one (the right hand's top, the left's bottom) for the first
/// and for a landing; on ledger lines the one farthest from the staff on each side. The hands are those the staves show
/// (<see cref="StaffHands"/>), the right on a treble staff and the left on a bass one. Pure.
/// </summary>
internal static class ReadingAnchors
{
    /// <summary>Middle C, a line below the treble staff and a line above the bass one, as a diatonic place (octave × 7 + step).</summary>
    private const int MiddleC = 4 * Steps;

    private const int Steps = 7;

    /// <summary>From a staff's bottom line to its top one: five lines and the four spaces between.</summary>
    private const int StaffHeight = 8;

    /// <summary>From the staff's bottom line down to the first note on a ledger line below it, and from the top line up: a third.</summary>
    private const int ToLedger = 2;

    /// <summary>
    /// The reference notes among <paramref name="chosen"/> (the place's notes), in time order, then by pitch.
    /// <paramref name="hands"/> holds each note's hand by id (a note without one is left out), and
    /// <paramref name="spelled"/> writes a note as the score does.
    /// </summary>
    public static IReadOnlyList<ReadingAnchor> Of(IReadOnlyList<Note> chosen, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, Func<Note, SpelledPitch> spelled)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(hands);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(spelled);
        var found = new Dictionary<string, (Note Note, Hand Hand, List<AnchorReason> Reasons)>(StringComparer.Ordinal);
        void Add(Note note, Hand hand, AnchorReason reason)
        {
            if (!found.TryGetValue(note.Id, out (Note Note, Hand Hand, List<AnchorReason> Reasons) anchor))
            {
                found[note.Id] = anchor = (note, hand, []);
            }

            anchor.Reasons.Add(reason);
        }

        foreach (Hand hand in new[] { Hand.Left, Hand.Right })
        {
            Note[][] struck = HandLeaps.Struck(chosen.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand));
            if (struck.Length > 0)
            {
                Add(Outer(struck[0], hand), hand, AnchorReason.First);
            }

            foreach (Note[] group in struck)
            {
                (int bottom, int top) = Staff(hand);
                Note low = group.MinBy(note => Place(spelled(note)))!;
                Note high = group.MaxBy(note => Place(spelled(note)))!;
                if (Place(spelled(low)) <= bottom - ToLedger)
                {
                    Add(low, hand, AnchorReason.Ledger);
                }

                if (Place(spelled(high)) >= top + ToLedger)
                {
                    Add(high, hand, AnchorReason.Ledger);
                }
            }
        }

        foreach (Note[] landing in HandLeaps.Landings(chosen, hands, meter))
        {
            Hand hand = hands[landing[0].Id];
            Add(Outer(landing, hand), hand, AnchorReason.Leap);
        }

        return [.. found.Values
            .OrderBy(static anchor => anchor.Note.Span.Onset).ThenBy(static anchor => anchor.Note.Pitch.MidiNumber).ThenBy(static anchor => anchor.Note.Id, StringComparer.Ordinal)
            .Select(static anchor => new ReadingAnchor(anchor.Note, anchor.Hand, anchor.Reasons))];
    }

    /// <summary>Of notes struck together, the one the others are read from: the right hand's top, the left's bottom.</summary>
    private static Note Outer(Note[] struck, Hand hand) =>
        hand == Hand.Right ? struck.MaxBy(static note => note.Pitch.MidiNumber)! : struck.MinBy(static note => note.Pitch.MidiNumber)!;

    /// <summary>The bottom and top lines of a hand's staff: E4 to F5 in the treble clef, G2 to A3 in the bass.</summary>
    private static (int Bottom, int Top) Staff(Hand hand) =>
        hand == Hand.Right ? (MiddleC + ToLedger, MiddleC + ToLedger + StaffHeight) : (MiddleC - ToLedger - StaffHeight, MiddleC - ToLedger);

    /// <summary>Where a written pitch stands, counted in lines and spaces from C0.</summary>
    private static int Place(SpelledPitch pitch) => (pitch.Octave * Steps) + pitch.Step;
}