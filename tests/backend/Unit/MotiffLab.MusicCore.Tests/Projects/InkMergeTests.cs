using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>The musician's strokes on two iPads (#1398): the eraser leaves pieces of a stroke, each a stroke of its own.</summary>
public class InkMergeTests
{
    private static InkStroke Line(string id, double u) => new(id, InkTool.Pen, InkColour.Carmine, 0.16, Tick.Zero, u, 1, [4, 0, 0.5], 0.5);

    private static Project With(Project project, params InkStroke[] ink) => project with { Marks = project.Marks with { Ink = ink } };

    private static IEnumerable<string> Merged(Project winner, Project loser, Project @base) =>
        Assert.IsType<MergedProject>(ProjectMerge.Merged(winner, loser, @base)).Project.Marks.Ink.Select(static stroke => stroke.Id).Order(StringComparer.Ordinal);

    [Fact]
    public void What_the_eraser_took_on_one_iPad_does_not_come_back_from_the_other_which_wrote_on()
    {
        Project both = With(ProjectMergeTests.Piece(), Line("long", 0.1), Line("other", 0.5));
        Project cut = With(both, Line("other", 0.5), Line("left", 0.1), Line("right", 0.3));
        Project wrote = With(both, Line("long", 0.1), Line("other", 0.5), Line("new", 0.7));

        Assert.Equal(["left", "new", "other", "right"], Merged(cut, wrote, both));
        Assert.Equal(["left", "new", "other", "right"], Merged(wrote, cut, both));
    }
}