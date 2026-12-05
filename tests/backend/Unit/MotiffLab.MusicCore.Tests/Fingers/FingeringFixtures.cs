using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
using MotiffLab.MusicCore.Tests.Notation;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>
/// The scales and arpeggios the fingering is measured on (decision record 0039), with the fingering every piano method
/// teaches for them (the ABRSM's «Scales and Arpeggios», as most methods since Czerny print it): two octaves up from the
/// tonic and back, the right hand from the tonic above middle C, the left an octave lower, each note an eighth, legato.
/// </summary>
internal static class FingeringFixtures
{
    public const long Eighth = 240;

    /// <summary>The major scales: tonic's pitch class, the right hand's fingers up two octaves, the left hand's.</summary>
    public static readonly (string Name, int Tonic, string Right, string Left)[] Major =
    [
        ("C", 0, "123123412312345", "543213214321321"),
        ("G", 7, "123123412312345", "543213214321321"),
        ("D", 2, "123123412312345", "543213214321321"),
        ("A", 9, "123123412312345", "543213214321321"),
        ("E", 4, "123123412312345", "543213214321321"),
        ("B", 11, "123123412312345", "432143213214321"),
        ("F#", 6, "234123123412312", "432132143213214"),
        ("Db", 1, "231234123123412", "321432132143213"),
        ("Ab", 8, "341231234123123", "321432132143213"),
        ("Eb", 3, "312341231234123", "321432132143213"),
        ("Bb", 10, "412312341231234", "321432132143213"),
        ("F", 5, "123412312341234", "543213214321321"),
    ];

    /// <summary>The harmonic minor scales, as <see cref="Major"/>.</summary>
    public static readonly (string Name, int Tonic, string Right, string Left)[] HarmonicMinor =
    [
        ("a", 9, "123123412312345", "543213214321321"),
        ("e", 4, "123123412312345", "543213214321321"),
        ("b", 11, "123123412312345", "432143213214321"),
        ("f#", 6, "341231234123123", "432132143213214"),
        ("c#", 1, "341231234123123", "321432132143213"),
        ("g#", 8, "341231234123123", "321321432132143"),
        ("eb", 3, "312341231234123", "214321321432132"),
        ("bb", 10, "412312341231234", "213214321321432"),
        ("f", 5, "123412312341234", "543213214321321"),
        ("c", 0, "123123412312345", "543213214321321"),
        ("g", 7, "123123412312345", "543213214321321"),
        ("d", 2, "123123412312345", "543213214321321"),
    ];

    /// <summary>Root-position triads two octaves up and back: name, tonic, minor, the right hand's fingers up, the left hand's (either of two the methods print).</summary>
    public static readonly (string Name, int Tonic, bool Minor, string Right, string[] Left)[] Arpeggios =
    [
        ("C", 0, false, "1231235", ["5421421"]),
        ("G", 7, false, "1231235", ["5421421"]),
        ("F", 5, false, "1231235", ["5421421"]),
        ("a", 9, true, "1231235", ["5421421", "5321321"]),
        ("d", 2, true, "1231235", ["5421421", "5321321"]),
        ("e", 4, true, "1231235", ["5421421", "5321321"]),
    ];

    private static readonly int[] s_major = [2, 2, 1, 2, 2, 2, 1];
    private static readonly int[] s_harmonicMinor = [2, 1, 2, 2, 1, 3, 1];

    /// <summary>A scale's pitches two octaves up from <paramref name="start"/> and back down.</summary>
    public static int[] Scale(int start, bool minor) => UpAndDown(start, minor ? s_harmonicMinor : s_major, 14);

    /// <summary>A triad's pitches two octaves up from <paramref name="start"/> and back down.</summary>
    public static int[] Arpeggio(int start, bool minor) => UpAndDown(start, minor ? [3, 4, 5] : [4, 3, 5], 6);

    /// <summary>The fingers up and back down, the same fingers on the way down.</summary>
    public static int[] UpAndDown(string up) => [.. up.Select(static digit => digit - '0'), .. up[..^1].Reverse().Select(static digit => digit - '0')];

    /// <summary>The pitches as eighths of one hand, legato, ids "n0", "n1", ….</summary>
    public static Note[] Line(int[] pitches, Hand hand) =>
        [.. pitches.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, index * Eighth, Eighth, hand: hand))];

    /// <summary>The fingers a hand's line gets, in its order.</summary>
    public static int[] FingersOf(Note[] line, Hand hand, PianoStrategy strategy = PianoStrategy.FewerShifts, FingeringContext? context = null)
    {
        HandFingering fingering = PianoFingering.Of(line, hand, [strategy], context ?? FingeringContext.Plain)[0];
        return [.. line.Select(note => fingering.Fingers[note.Id])];
    }

    private static int[] UpAndDown(int start, int[] steps, int count)
    {
        var up = new List<int> { start };
        for (int index = 0; index < count; index++)
        {
            up.Add(up[^1] + steps[index % steps.Length]);
        }

        return [.. up, .. up.Take(up.Count - 1).Reverse()];
    }
}