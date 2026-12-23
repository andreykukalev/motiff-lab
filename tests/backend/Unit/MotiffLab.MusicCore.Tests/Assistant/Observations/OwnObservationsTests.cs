using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Assistant.Observations;

/// <summary>The rules of the musician's own observations (brief 4.14.9): their words, their order, an edit, a deletion and its way back.</summary>
public class OwnObservationsTests
{
    private static readonly DateTimeOffset s_first = new(2026, 12, 19, 10, 0, 0, TimeSpan.Zero);
    private static readonly DateTimeOffset s_second = new(2026, 12, 22, 14, 5, 11, TimeSpan.Zero);

    internal static DateTimeOffset Later { get; } = new(2026, 12, 23, 8, 0, 0, TimeSpan.Zero);

    /// <summary>The observations of the golden file: two, the later one on two lines.</summary>
    internal static OwnObservations Two() => OwnObservations.None
        .Added("В миноре перед тоникой часто E7, а не E.", s_first, IdSource.Numbered).Observations
        .Added("Мелодия качается на полутон, бас стоит.\nЭто держит напряжение.", s_second, IdSource.Numbered).Observations;

    [Fact]
    public void An_observation_keeps_the_words_with_their_ends_trimmed_and_one_kind_of_line_break()
    {
        (OwnObservations made, string id) = OwnObservations.None.Added("  Бас стоит.\r\nМелодия качается. \n", s_first, IdSource.Numbered);

        Assert.Equal(new OwnObservation("obs_0001", "Бас стоит.\nМелодия качается.", s_first, s_first), made.Find(id));
        Assert.Throws<ArgumentException>(() => made.Added(" \n ", s_second, IdSource.Numbered));
        Assert.StartsWith("obs_", OwnObservations.None.Added("a", s_first, IdSource.Random).Id, StringComparison.Ordinal);
    }

    [Fact]
    public void The_latest_written_stands_first_and_an_edit_does_not_move_one()
    {
        OwnObservations edited = Two().Edited("obs_0001", "Перед тоникой E7", Later);

        Assert.Equal(["obs_0002", "obs_0001"], edited.Latest.Select(static each => each.Id));
        Assert.Equal(new OwnObservation("obs_0001", "Перед тоникой E7", s_first, Later), edited.Find("obs_0001"));
    }

    [Fact]
    public void Of_two_written_in_one_second_the_later_stands_first()
    {
        OwnObservations both = OwnObservations.None.Added("a", s_first, IdSource.Numbered).Observations.Added("b", s_first, IdSource.Numbered).Observations;

        Assert.Equal(["b", "a"], both.Latest.Select(static each => each.Text));
    }

    [Fact]
    public void The_same_words_change_nothing_and_none_are_refused()
    {
        Assert.Equal(Two(), Two().Edited("obs_0001", " В миноре перед тоникой часто E7, а не E. ", Later));
        Assert.Throws<ArgumentException>(() => Two().Edited("obs_0001", " ", Later));
        Assert.Throws<KeyNotFoundException>(() => Two().Edited("obs_9", "a", Later));
    }

    [Fact]
    public void A_deleted_one_comes_back_whole_to_its_place_once()
    {
        OwnObservations two = Two();
        OwnObservations kept = two with { All = [two.All[0] with { Unknown = [new UnknownField("place", "{}")] }, two.All[1]] };

        OwnObservations back = kept.Deleted("obs_0001").Restored(kept.All[0]);

        Assert.Equal(kept.Latest, back.Latest);
        Assert.Equal(back, back.Restored(kept.All[0]));
        Assert.Throws<KeyNotFoundException>(() => kept.Deleted("obs_9"));
    }
}