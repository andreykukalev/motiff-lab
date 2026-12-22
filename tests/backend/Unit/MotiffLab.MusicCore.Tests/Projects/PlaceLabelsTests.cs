using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The labels of приёмы of one piece (brief 4.11.10, decision record 0044): the musician's words on a place, several to a
/// place, one label whatever its letter case and with ё as е, renamed and deleted on every place at once.
/// </summary>
public class PlaceLabelsTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 14, 9, 0, 0, TimeSpan.Zero);

    private static readonly TickSpan s_leap = new(new Tick(3840), 1920);

    private static readonly TickSpan s_episode = new(new Tick(9600), 1920);

    private static IReadOnlyList<PlaceLabel> Put(IReadOnlyList<PlaceLabel> labels, TickSpan span, string name, int minutes = 0) =>
        PlaceLabels.Added(labels, span, name, s_now.AddMinutes(minutes));

    [Theory]
    [InlineData("Перелёт левой", "перелет ЛЕВОЙ", true)]
    [InlineData("  сексты ", "Сексты", true)]
    [InlineData("тихие   повторы", "тихие повторы", true)]
    [InlineData("ЁЛКА", "елка", true)]
    [InlineData("сексты", "секста", false)]
    [InlineData("trill", "Trill", true)]
    [InlineData("трель", "трели", false)]
    public void Two_names_are_one_label_whatever_their_letter_case_and_with_yo_as_ye(string one, string other, bool same)
    {
        Assert.Equal(same, PlaceLabels.Same(one, other));
    }

    [Fact]
    public void A_place_carries_several_labels_each_once_in_the_spelling_the_piece_has()
    {
        IReadOnlyList<PlaceLabel> labels = Put([], s_leap, "  Перелёт  левой ");
        labels = Put(labels, s_leap, "сексты", 1);
        labels = Put(labels, s_episode, "перелет ЛЕВОЙ", 2);
        IReadOnlyList<PlaceLabel> again = Put(labels, s_leap, "ПЕРЕЛЕТ левой", 3);

        Assert.Equal(["Перелёт левой", "сексты"], PlaceLabels.At(labels, s_leap).Select(static label => label.Name));
        // The second place takes the spelling the piece has already; the place that carries it already is left as it is.
        Assert.Equal((s_episode, "Перелёт левой", s_now.AddMinutes(2)), (labels[2].Span, labels[2].Name, labels[2].At));
        Assert.Same(labels, again);
        Assert.Throws<ArgumentException>(() => Put(labels, s_leap, "   "));
    }

    [Fact]
    public void A_label_is_taken_off_one_place_and_stays_on_the_others()
    {
        IReadOnlyList<PlaceLabel> labels = Put(Put(Put([], s_leap, "перелёт левой"), s_leap, "сексты", 1), s_episode, "перелёт левой", 2);

        IReadOnlyList<PlaceLabel> removed = PlaceLabels.Removed(labels, s_leap, "Перелет левой");

        Assert.Equal([(s_leap, "сексты"), (s_episode, "перелёт левой")], removed.Select(static label => (label.Span, label.Name)));
        Assert.Same(removed, PlaceLabels.Removed(removed, s_leap, "перелёт левой"));
    }

    [Fact]
    public void A_rename_reaches_every_place_and_onto_a_name_the_piece_has_the_two_are_one()
    {
        IReadOnlyList<PlaceLabel> labels = Put(Put(Put([], s_leap, "перелёт левой", 5), s_leap, "скачки", 1), s_episode, "перелёт левой", 2);

        IReadOnlyList<PlaceLabel> renamed = PlaceLabels.Renamed(labels, "ПЕРЕЛЕТ ЛЕВОЙ", "Скачки");

        // The place that carried both carries the one, put when the earlier was.
        Assert.Equal([(s_leap, "Скачки", s_now.AddMinutes(1)), (s_episode, "Скачки", s_now.AddMinutes(2))], renamed.Select(static label => (label.Span, label.Name, label.At)));
        // A new spelling of the same name is a rename too.
        Assert.All(PlaceLabels.Renamed(renamed, "скачки", "скачки в басу"), static label => Assert.Equal("скачки в басу", label.Name));
        Assert.Equal(["СКАЧКИ", "СКАЧКИ"], PlaceLabels.Renamed(renamed, "скачки", "СКАЧКИ").Select(static label => label.Name));
        Assert.Same(labels, PlaceLabels.Renamed(labels, "трель", "трели"));
        Assert.Throws<ArgumentException>(() => PlaceLabels.Renamed(labels, "скачки", " "));
    }

    [Fact]
    public void A_delete_takes_the_label_off_every_place_and_leaves_the_others()
    {
        IReadOnlyList<PlaceLabel> labels = Put(Put(Put([], s_leap, "перелёт левой"), s_leap, "сексты", 1), s_episode, "Перелет левой", 2);

        IReadOnlyList<PlaceLabel> deleted = PlaceLabels.Deleted(labels, "ПЕРЕЛЁТ ЛЕВОЙ");

        Assert.Equal([(s_leap, "сексты")], deleted.Select(static label => (label.Span, label.Name)));
        Assert.Same(deleted, PlaceLabels.Deleted(deleted, "перелёт левой"));
    }

    [Fact]
    public void Two_copies_merge_by_place_and_name_with_no_conflict()
    {
        IReadOnlyList<PlaceLabel> before = Put(Put([], s_leap, "перелёт левой"), s_episode, "сексты", 1);
        // Here: the sixths taken off, a trill put. There: the same label put on the episode later in another spelling.
        IReadOnlyList<PlaceLabel> here = Put(PlaceLabels.Removed(before, s_episode, "сексты"), s_episode, "трель", 10);
        IReadOnlyList<PlaceLabel> there = Put(Put(before, s_episode, "Трель", 20), s_leap, "тихие повторы", 21);

        IReadOnlyList<PlaceLabel> merged = PlaceLabels.Merged(here, there, before);
        IReadOnlyList<PlaceLabel> union = PlaceLabels.Merged(here, there, null);

        Assert.Equal(
            [(s_leap, "перелёт левой", 0), (s_leap, "тихие повторы", 21), (s_episode, "трель", 10)],
            merged.Select(static label => (label.Span, label.Name, (int)(label.At - s_now).TotalMinutes)));
        // With no base nothing is taken off: what either copy has stays.
        Assert.Contains(union, static label => label.Name == "сексты");
        // The same from the other side, but the spelling, which is the first copy's.
        Assert.Equal(merged.Select(static label => (label.Span, label.Key, label.At)), PlaceLabels.Merged(there, here, before).Select(static label => (label.Span, label.Key, label.At)));
    }
}
