using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;

using Xunit.Abstractions;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>The fingering's quality measured (decision record 0039): the scales and arpeggios against the methods' fingering.</summary>
public class FingeringQualityTests(ITestOutputHelper output)
{
    [Fact]
    public void Scales()
    {
        foreach (Hand hand in new[] { Hand.Right, Hand.Left })
        {
            int matched = 0;
            foreach ((string name, int tonic, string right, string left, bool minor) in FingeringFixtures.Major.Select(static s => (s.Name, s.Tonic, s.Right, s.Left, false))
                .Concat(FingeringFixtures.HarmonicMinor.Select(static s => (s.Name, s.Tonic, s.Right, s.Left, true))))
            {
                int start = (hand == Hand.Right ? 60 : 48) + tonic;
                int[] expected = FingeringFixtures.UpAndDown(hand == Hand.Right ? right : left);
                int[] got = FingeringFixtures.FingersOf(FingeringFixtures.Line(FingeringFixtures.Scale(start, minor), hand), hand);
                bool same = expected.SequenceEqual(got);
                matched += same ? 1 : 0;
                if (!same)
                {
                    output.WriteLine($"{hand} {name}: expected {string.Concat(expected)} got {string.Concat(got)}");
                }
            }

            output.WriteLine($"{hand}: {matched} of 24");
        }
    }
}
