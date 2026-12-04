using MotiffLab.MusicCore.Fingers;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>The cheapest path both fingering engines share (decision records 0038 and 0039).</summary>
public class CheapestPathTests
{
    /// <summary>Two first ways, "a" cheaper; one middle way; the last move costs 10 for a path carried from "a", 0 from "b".</summary>
    private static int[] Through(int keep) => CheapestPath.Through<string, string>(
        [["a", "b"], ["m"], ["z"]],
        static way => way == "b" ? 1 : 0,
        static way => way,
        static (index, from, carried, to) => to == "z" && carried == "a" ? 10 : 0,
        static (carried, way) => carried,
        keep);

    [Fact]
    public void One_kept_way_follows_the_cheapest_start_as_the_guitar_needs()
    {
        Assert.Equal([0, 0, 0], Through(keep: 1));
    }

    [Fact]
    public void Two_kept_ways_find_a_path_dearer_at_first_and_cheaper_later()
    {
        Assert.Equal([1, 0, 0], Through(keep: 2));
    }
}