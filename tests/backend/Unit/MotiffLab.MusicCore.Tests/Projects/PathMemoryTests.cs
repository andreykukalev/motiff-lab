using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The rules of the path memory (decision record 0040, v1.16 plan item 4): a step joins the place of its span or starts one,
/// the doors each once in their order, the last door the latest step's, at most <see cref="PathMemory.MaxPlaces"/> places,
/// two records of one place united, and two devices' places merged span by span.
/// </summary>
public class PathMemoryTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 8, 10, 0, 0, TimeSpan.Zero);

    private static TickSpan Bars(int first, int last) => TickSpan.FromBounds(new Tick((first - 1) * 1440), new Tick(last * 1440));

    private static PathPlace Place(TickSpan span, PathDoor last, int minutes, params PathDoor[] doors) => new(span, doors, last, s_now.AddMinutes(minutes));

    [Fact]
    public void A_step_at_a_new_span_starts_a_place_and_at_the_same_span_joins_it_whatever_its_length()
    {
        IReadOnlyList<PathPlace> places = PathMemory.Step([], Bars(9, 12), PathDoor.HowToPlay, s_now);
        places = PathMemory.Step(places, Bars(1, 4), PathDoor.Listen, s_now.AddMinutes(1));
        places = PathMemory.Step(places, Bars(9, 12), PathDoor.Listen, s_now.AddMinutes(2));
        places = PathMemory.Step(places, Bars(9, 9), PathDoor.Understand, s_now.AddMinutes(3));

        Assert.Equal([Bars(1, 4), Bars(9, 9), Bars(9, 12)], places.Select(static place => place.Span));
        PathPlace worked = places[2];
        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay], worked.Doors);
        Assert.Equal((PathDoor.Listen, s_now.AddMinutes(2)), (worked.Last, worked.At));
        Assert.Equal(PathDoor.Understand, worked.Next(tried: false));
        Assert.Equal(Bars(9, 9), PathMemory.Latest(places)!.Span);
    }

    [Fact]
    public void The_next_door_is_the_first_not_passed_and_none_when_every_one_was()
    {
        Assert.Equal(PathDoor.Listen, Place(Bars(1, 1), PathDoor.Own, 0, PathDoor.Own).Next(tried: false));
        Assert.Null(Place(Bars(1, 1), PathDoor.Next, 0, Enum.GetValues<PathDoor>()).Next(tried: true));
        Assert.Null(PathMemory.Latest([]));
    }

    [Fact]
    public void Try_first_is_advised_only_on_a_piece_where_it_was_passed_somewhere()
    {
        // The 1.18 plan's default 2: before «Сам» was passed anywhere in the piece, the advice after listening is «Как сыграть».
        PathPlace heard = Place(Bars(1, 4), PathDoor.Listen, 0, PathDoor.Listen);
        PathPlace tried = Place(Bars(5, 8), PathDoor.TryFirst, 1, PathDoor.Listen, PathDoor.TryFirst);
        Assert.False(PathMemory.Tried([heard]));
        Assert.Equal(PathDoor.HowToPlay, heard.Next(PathMemory.Tried([heard])));
        Assert.True(PathMemory.Tried([heard, tried]));
        Assert.Equal(PathDoor.TryFirst, heard.Next(PathMemory.Tried([heard, tried])));
        Assert.Equal(PathDoor.HowToPlay, tried.Next(tried: true));
        Assert.Null(Place(Bars(1, 1), PathDoor.Next, 0, [.. Enum.GetValues<PathDoor>().Where(static door => door != PathDoor.TryFirst)]).Next(tried: false));
    }

    [Fact]
    public void Try_first_passed_passes_listening_so_the_next_is_how_to_play()
    {
        // The 1.18 plan's item 7: «пробовали сами. Дальше — как сыграть», the place heard whole or not, as the shelf fills it.
        Assert.Equal(PathDoor.HowToPlay, Place(Bars(5, 8), PathDoor.TryFirst, 0, PathDoor.TryFirst).Next(tried: true));
        Assert.Null(Place(Bars(5, 8), PathDoor.Next, 0, [.. Enum.GetValues<PathDoor>().Where(static door => door != PathDoor.Listen)]).Next(tried: true));
        Assert.Equal(PathDoor.Listen, Place(Bars(5, 8), PathDoor.HowToPlay, 0, PathDoor.HowToPlay).Next(tried: true));
    }

    [Fact]
    public void Past_the_most_places_the_oldest_goes_and_the_step_stays()
    {
        IReadOnlyList<PathPlace> places = [.. Enumerable.Range(1, PathMemory.MaxPlaces).Select(bar => Place(Bars(bar, bar), PathDoor.Listen, bar, PathDoor.Listen))];

        IReadOnlyList<PathPlace> kept = PathMemory.Step(places, Bars(1, 2), PathDoor.Own, s_now);

        Assert.Equal(PathMemory.MaxPlaces, kept.Count);
        Assert.DoesNotContain(kept, static place => place.Span == Bars(1, 1));
        Assert.Contains(kept, static place => place.Span == Bars(1, 2));
    }

    [Fact]
    public void Two_records_of_one_place_are_one_with_the_doors_of_both_and_the_last_door_of_the_later()
    {
        PathPlace here = Place(Bars(5, 8), PathDoor.HowToPlay, 5, PathDoor.Listen, PathDoor.HowToPlay);
        PathPlace there = Place(Bars(5, 8), PathDoor.Own, 9, PathDoor.Own);

        PathPlace one = Assert.Single(PathMemory.Ordered([here, there]));

        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay, PathDoor.Own], one.Doors);
        Assert.Equal((PathDoor.Own, s_now.AddMinutes(9)), (one.Last, one.At));
        Assert.Equal(one, PathMemory.United(there, here));
    }

    [Fact]
    public void Two_devices_places_merge_their_doors_united_and_the_later_time_says_the_last_door()
    {
        PathPlace before = Place(Bars(1, 4), PathDoor.Listen, 0, PathDoor.Listen);
        PathPlace here = Place(Bars(1, 4), PathDoor.HowToPlay, 10, PathDoor.Listen, PathDoor.HowToPlay);
        PathPlace there = Place(Bars(1, 4), PathDoor.Understand, 20, PathDoor.Listen, PathDoor.Understand);
        PathPlace elsewhere = Place(Bars(9, 12), PathDoor.Own, 5, PathDoor.Own);

        IReadOnlyList<PathPlace> merged = PathMemory.Merged([here], [there, elsewhere], [before]);

        Assert.Equal([Bars(1, 4), Bars(9, 12)], merged.Select(static place => place.Span));
        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay, PathDoor.Understand], merged[0].Doors);
        Assert.Equal((PathDoor.Understand, s_now.AddMinutes(20)), (merged[0].Last, merged[0].At));
        Assert.Equal(merged, PathMemory.Merged([there, elsewhere], [here], [before]));
    }

    [Fact]
    public void A_place_changed_on_one_side_only_takes_that_side_and_one_dropped_since_the_base_goes_unless_there_is_no_base()
    {
        PathPlace kept = Place(Bars(1, 4), PathDoor.Listen, 0, PathDoor.Listen);
        PathPlace dropped = Place(Bars(5, 8), PathDoor.Listen, 1, PathDoor.Listen);
        PathPlace changed = Place(Bars(1, 4), PathDoor.Own, 7, PathDoor.Listen, PathDoor.Own);

        Assert.Equal([changed], PathMemory.Merged([kept], [changed, dropped], [kept, dropped]));
        Assert.Equal([changed, dropped], PathMemory.Merged([kept], [changed, dropped], null));
    }
}