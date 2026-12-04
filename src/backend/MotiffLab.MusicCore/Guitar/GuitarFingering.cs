using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>Where the left hand's first finger rests from an onset on: the fret its position is named by.</summary>
internal readonly record struct HandPosition(Tick At, int Fret);

/// <summary>
/// The left hand's fingers of a guitar version (version 1.10, decision record 0038 section 9): derived from the places the
/// engine laid the notes at, with no search of its own. At each onset the hand can be where its first finger reaches every
/// fretted note sounding (<see cref="Fretboard.HandOf"/>). Its position, the fret its first finger rests at, stays while
/// every onset allows it, and open strings alone never move it; at the first fretted note, and where it must move, the
/// first finger goes to the lowest fret the hand plays until it must move again (the highest fret every onset from there
/// in a row allows). A fretted note takes the finger its fret is from the position (fret − position + 1); a note beyond
/// the four frets the fingers cover (a stretch) takes the fourth and each lower fret of the onset a finger less than the
/// next fret up; notes at one fret take one finger (a barre); a note held on keeps the finger it was struck with, and a
/// note struck above it takes a higher one. An open string is 0. Pure: the same notes give the same fingers.
/// </summary>
/// <param name="Fingers">Each note's finger by id: 1 to 4, 0 for an open string.</param>
/// <param name="Positions">The hand's position at the first fretted note and wherever it moves, in time order.</param>
internal sealed record GuitarFingering(IReadOnlyDictionary<string, int> Fingers, IReadOnlyList<HandPosition> Positions)
{
    /// <summary>The fingers of the notes as they are laid, in the version's order.</summary>
    public static GuitarFingering Of(IReadOnlyList<FrettedNote> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        Tick[] onsets = [.. notes.Select(static note => note.Note.Span.Onset).Distinct().Order()];
        FrettedNote[][] sounding = Sounding(notes, onsets);
        (int Low, int High)?[] hands = [.. sounding.Select(static each => Fretboard.HandOf([.. each.Select(static note => note.Position)]))];
        var fingers = new Dictionary<string, int>(StringComparer.Ordinal);
        var positions = new List<HandPosition>();
        int position = 0;
        for (int index = 0; index < onsets.Length; index++)
        {
            if (hands[index] is { } hand && (positions.Count == 0 || position < hand.Low || position > hand.High))
            {
                position = Lowest(hands, index);
                positions.Add(new HandPosition(onsets[index], position));
            }

            Finger(sounding[index], onsets[index], position, fingers);
        }

        return new GuitarFingering(fingers, positions);
    }

    /// <summary>At each onset, the notes struck there and those held over it, in one pass over the notes in time order.</summary>
    private static FrettedNote[][] Sounding(IReadOnlyList<FrettedNote> notes, Tick[] onsets)
    {
        FrettedNote[] ordered = [.. notes.OrderBy(static note => note.Note.Span.Onset)];
        var held = new List<FrettedNote>();
        int next = 0;
        return [.. onsets.Select(at =>
        {
            held.RemoveAll(note => note.Note.Span.End <= at);
            while (next < ordered.Length && ordered[next].Note.Span.Onset == at)
            {
                held.Add(ordered[next++]);
            }

            return held.ToArray();
        })];
    }

    /// <summary>
    /// The fret the first finger goes to at <paramref name="from"/>: the highest that every onset from there allows, as many
    /// in a row as share one (an onset on open strings alone allows any).
    /// </summary>
    private static int Lowest((int Low, int High)?[] hands, int from)
    {
        (int Low, int High) shared = hands[from]!.Value;
        for (int index = from + 1; index < hands.Length; index++)
        {
            if (hands[index] is { } next)
            {
                (int low, int high) = (Math.Max(shared.Low, next.Low), Math.Min(shared.High, next.High));
                if (low > high)
                {
                    break;
                }

                shared = (low, high);
            }
        }

        return shared.High;
    }

    /// <summary>
    /// The fingers of the notes struck at <paramref name="at"/>, with the hand at <paramref name="position"/>: an open string
    /// 0; the fretted ones from the highest fret down, each its fret's finger, below the next fret's up and the same at
    /// the same fret; then from the lowest up, above a held note's.
    /// </summary>
    private static void Finger(FrettedNote[] sounding, Tick at, int position, Dictionary<string, int> fingers)
    {
        foreach (FrettedNote open in sounding.Where(note => note.Note.Span.Onset == at && note.Position.Fret == 0))
        {
            fingers[open.Note.Id] = 0;
        }

        FrettedNote[] fretted = [.. sounding.Where(static note => note.Position.Fret > 0).OrderBy(static note => note.Position.Fret).ThenByDescending(static note => note.Position.String)];
        bool[] held = [.. fretted.Select(note => note.Note.Span.Onset < at && fingers.ContainsKey(note.Note.Id))];
        int[] chosen = new int[fretted.Length];
        for (int index = fretted.Length - 1; index >= 0; index--)
        {
            int fret = fretted[index].Position.Fret;
            bool barre = index + 1 < fretted.Length && fretted[index + 1].Position.Fret == fret;
            int above = index + 1 < fretted.Length ? chosen[index + 1] : Fretboard.MaxFingers + 1;
            chosen[index] = held[index] ? fingers[fretted[index].Note.Id] : barre ? above : Math.Max(1, Math.Min(fret - position + 1, above - 1));
        }

        for (int index = 1; index < fretted.Length; index++)
        {
            bool barre = fretted[index - 1].Position.Fret == fretted[index].Position.Fret;
            if (!held[index] && !barre && chosen[index] <= chosen[index - 1])
            {
                chosen[index] = Math.Min(Fretboard.MaxFingers, chosen[index - 1] + 1);
            }
        }

        for (int index = 0; index < fretted.Length; index++)
        {
            if (!held[index])
            {
                fingers[fretted[index].Note.Id] = chosen[index];
            }
        }
    }
}