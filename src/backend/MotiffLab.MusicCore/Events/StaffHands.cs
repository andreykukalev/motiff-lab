namespace MotiffLab.MusicCore.Events;

/// <summary>
/// The hand each note's staff shows, one rule for the score's staves (<c>Notation.StaffVoices</c>) and the fingering
/// (<c>Fingers.FingeringSuggestion</c>), taken over a whole piece's notes: a track goes on two staves, as a piano part, when
/// its notes carry hands or when it is the piece's only track and its notes reach both clefs (beyond a fourth on either side
/// of middle C); there a note takes its own hand, else the right from middle C up and the left below. A track on one staff
/// is the right hand's on a treble staff and the left's on a bass staff (most notes below middle C).
/// </summary>
internal static class StaffHands
{
    public const int MiddleC = 60;

    /// <summary>A track within this of middle C on both sides stays on one staff.</summary>
    private const int OneStaff = 5;

    /// <summary>Whether a track's <paramref name="notes"/> go on two staves, in a piece of <paramref name="tracks"/> tracks.</summary>
    public static bool OnTwoStaves(IReadOnlyCollection<Note> notes, int tracks)
    {
        ArgumentNullException.ThrowIfNull(notes);
        return notes.Any(static note => note.Hand is not null)
            || (tracks == 1 && notes.Any(static note => note.Pitch.MidiNumber < MiddleC - OneStaff) && notes.Any(static note => note.Pitch.MidiNumber > MiddleC + OneStaff));
    }

    /// <summary>The hand of a note on two staves: its own, else the right from middle C up.</summary>
    public static Hand OnTwoStaves(Note note)
    {
        ArgumentNullException.ThrowIfNull(note);
        return note.Hand?.Value ?? (note.Pitch.MidiNumber >= MiddleC ? Hand.Right : Hand.Left);
    }

    /// <summary>
    /// Whether a note's hand is the app's guess rather than the file's or the player's: none given, inferred, or detected (a
    /// scan's staff). One rule for the fingering's and the hand leaps' "hands inferred".
    /// </summary>
    public static bool IsInferred(Note note)
    {
        ArgumentNullException.ThrowIfNull(note);
        return note.Hand is not { } hand || hand.Attribution.Provenance is Provenance.Inferred or Provenance.Detected;
    }

    /// <summary>Whether most of the notes are at or above middle C (true), most below (false), or neither (null).</summary>
    public static bool? MostlyHigh(IEnumerable<Note> notes)
    {
        int high = 0;
        int low = 0;
        foreach (Note note in notes)
        {
            (high, low) = note.Pitch.MidiNumber >= MiddleC ? (high + 1, low) : (high, low + 1);
        }

        return high > low ? true : low > high ? false : null;
    }

    /// <summary>Each of the piece's <paramref name="notes"/>' hand as its staff shows it, by note id.</summary>
    public static Dictionary<string, Hand> Of(IReadOnlyList<Note> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        var hands = new Dictionary<string, Hand>(StringComparer.Ordinal);
        IGrouping<int, Note>[] tracks = [.. notes.GroupBy(static note => note.Track)];
        foreach (IGrouping<int, Note> track in tracks)
        {
            Note[] trackNotes = [.. track];
            bool two = OnTwoStaves(trackNotes, tracks.Length);
            Hand one = MostlyHigh(trackNotes) == false ? Hand.Left : Hand.Right;
            foreach (Note note in trackNotes)
            {
                hands[note.Id] = two ? OnTwoStaves(note) : one;
            }
        }

        return hands;
    }
}