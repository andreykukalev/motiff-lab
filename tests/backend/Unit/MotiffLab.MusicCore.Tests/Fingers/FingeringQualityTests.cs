using System.Diagnostics;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Tests.Guitar;

using Xunit.Abstractions;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>
/// The fingering's quality and speed measured (decision record 0039, the item note): the 24 scales and six arpeggios against
/// the methods' fingering, «Меньше перемещений», each hand, the tonic known; the counts are a ratchet (worse fails: raise
/// them as the rules improve). The target (20 of 24 scales, 4 of 6 arpeggios) is measured on «Меньше перемещений» only:
/// «По позициям» makes a stretch dear, so it plays the minor arpeggios without the methods' stretch on purpose. Für Elise
/// is timed whole.
/// </summary>
public class FingeringQualityTests(ITestOutputHelper output)
{
    /// <summary>Scales matched note for note, two octaves up and down, of 24 (the item note explains each miss).</summary>
    private const int RightScales = 22;

    private const int LeftScales = 23;

    /// <summary>Arpeggios matched note for note, of 6 (the left hand's majors miss: the item note says why).</summary>
    private const int RightArpeggios = 6;

    private const int LeftArpeggios = 3;

    [Theory]
    [InlineData(nameof(Hand.Right), RightScales)]
    [InlineData(nameof(Hand.Left), LeftScales)]
    public void Scales_match_the_methods_fingering(string handName, int least)
    {
        Hand hand = Enum.Parse<Hand>(handName);
        int matched = 0;
        foreach ((string name, int tonic, string right, string left, bool minor) in FingeringFixtures.Major.Select(static s => (s.Name, s.Tonic, s.Right, s.Left, false))
            .Concat(FingeringFixtures.HarmonicMinor.Select(static s => (s.Name, s.Tonic, s.Right, s.Left, true))))
        {
            int[] expected = FingeringFixtures.UpAndDown(hand == Hand.Right ? right : left);
            int[] got = FingeringFixtures.FingersOf(FingeringFixtures.Line(FingeringFixtures.Scale((hand == Hand.Right ? 60 : 48) + tonic, minor), hand), hand, context: FingeringContext.Plain with { Tonic = tonic });
            matched += expected.SequenceEqual(got) ? 1 : 0;
            output.WriteLine($"{hand} {name}: {(expected.SequenceEqual(got) ? "=" : "≠")} method {string.Concat(expected)} engine {string.Concat(got)}");
        }

        output.WriteLine($"{hand}: {matched} of 24");
        Assert.True(matched >= least, $"{matched} of 24 scales, at least {least}");
    }

    [Fact]
    public void Arpeggios_match_the_methods_fingering()
    {
        int right = 0;
        int left = 0;
        foreach ((string name, int tonic, bool minor, string rightUp, string[] leftUp) in FingeringFixtures.Arpeggios)
        {
            FingeringContext context = FingeringContext.Plain with { Tonic = tonic };
            int[] gotRight = FingeringFixtures.FingersOf(FingeringFixtures.Line(FingeringFixtures.Arpeggio(60 + tonic, minor), Hand.Right), Hand.Right, context: context);
            int[] gotLeft = FingeringFixtures.FingersOf(FingeringFixtures.Line(FingeringFixtures.Arpeggio(48 + tonic, minor), Hand.Left), Hand.Left, context: context);
            right += FingeringFixtures.UpAndDown(rightUp).SequenceEqual(gotRight) ? 1 : 0;
            left += leftUp.Any(up => FingeringFixtures.UpAndDown(up).SequenceEqual(gotLeft)) ? 1 : 0;
            output.WriteLine($"{name}: right {string.Concat(gotRight)} (method {rightUp}…), left {string.Concat(gotLeft)} (method {string.Join(" or ", leftUp)}…)");
        }

        output.WriteLine($"arpeggios: right {right} of 6, left {left} of 6");
        Assert.True(right >= RightArpeggios, $"{right} of 6 right-hand arpeggios, at least {RightArpeggios}");
        Assert.True(left >= LeftArpeggios, $"{left} of 6 left-hand arpeggios, at least {LeftArpeggios}");
    }

    [Fact]
    public void Fur_Elise_is_fingered_well_within_a_second()
    {
        ImportedPiece elise = GuitarFixtures.FurElise;
        Note[] bars = [.. elise.Notes.Where(note => elise.Meter.BarAt(note.Span.Onset).Number <= 32)];
        FingeringSuggestion.Of(bars, new Dictionary<string, int>(), HandSize.Medium, [], [], Enum.GetValues<PianoStrategy>());

        var watch = Stopwatch.StartNew();
        FingeringSuggestion.Of(bars, new Dictionary<string, int>(), HandSize.Medium, [], [], Enum.GetValues<PianoStrategy>());
        TimeSpan thirtyTwo = watch.Elapsed;
        watch.Restart();
        FingeringSuggestion whole = FingeringSuggestion.Of(elise.Notes, new Dictionary<string, int>(), HandSize.Medium, [], [], Enum.GetValues<PianoStrategy>());
        TimeSpan all = watch.Elapsed;

        output.WriteLine($"32 bars ({bars.Length} notes): {thirtyTwo.TotalMilliseconds:0} ms; whole ({elise.Notes.Count} notes): {all.TotalMilliseconds:0} ms; strategies {whole.Strategies.Count}");
        Assert.True(thirtyTwo < TimeSpan.FromSeconds(0.3), $"32 bars in {thirtyTwo.TotalMilliseconds} ms");
        Assert.True(all < TimeSpan.FromSeconds(1), $"the whole piece in {all.TotalMilliseconds} ms");
    }
}