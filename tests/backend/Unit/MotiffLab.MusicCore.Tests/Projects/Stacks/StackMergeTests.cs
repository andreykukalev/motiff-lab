using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Stacks;

namespace MotiffLab.MusicCore.Tests.Projects.Stacks;

/// <summary>One stack on all the musician's iPads (0054; the designer's behaviour, part 11, and his check М1).</summary>
public class StackMergeTests
{
    private readonly Ipad.Server _server = new();

    /// <summary>Two iPads that have synced these pieces already.</summary>
    private (Ipad One, Ipad Two) Shared(params string[] pieces)
    {
        Ipad one = new(pieces), two = new();
        one.Sync(_server, 0);
        two.Sync(_server, 0);
        Assert.Equal(pieces, two.Ids);
        return (one, two);
    }

    /// <summary>The iPads sync in turn until neither has anything to say; both then hold what is online.</summary>
    private string[] Settle(int minute, params Ipad[] ipads)
    {
        foreach (Ipad ipad in ipads.Concat(ipads))
        {
            ipad.Sync(_server, minute);
        }

        int saves = _server.Saves;
        foreach (Ipad ipad in ipads)
        {
            ipad.Sync(_server, minute + 1);
            Assert.Equal(StackFile.Write(_server.Stack), StackFile.Write(ipad.Stack));
        }

        Assert.Equal(saves, _server.Saves);
        return [.. _server.Stack.Pieces.Select(static piece => piece.Id)];
    }

    [Fact]
    public void A_piece_put_on_one_ipad_comes_to_the_other_at_the_same_place()
    {
        (Ipad one, Ipad two) = Shared("a", "b");
        one.Change(1, "a", "c", "b");

        Assert.Equal(["a", "c", "b"], Settle(2, one, two));
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Changes_made_on_both_offline_all_count_whichever_comes_online_first(bool oneFirst)
    {
        (Ipad one, Ipad two) = Shared("a", "b", "c");
        one.Change(1, "a", "b", "c", "d");
        two.Change(2, "a", "c");

        Assert.Equal(["a", "c", "d"], oneFirst ? Settle(3, one, two) : Settle(3, two, one));
    }

    [Theory]
    [InlineData(1, "a", "b")]
    [InlineData(5, "a")]
    public void For_one_piece_the_last_action_counts(int takenOffAt, params string[] expected)
    {
        (Ipad one, Ipad two) = Shared("a", "b");
        two.Change(2, "a");
        two.Change(3, "a", "b");
        one.Change(takenOffAt, "a");

        Assert.Equal(expected, Settle(6, one, two));
    }

    [Fact]
    public void The_order_is_the_one_changed_last_and_the_others_new_pieces_go_to_the_end()
    {
        (Ipad one, Ipad two) = Shared("a", "b", "c");
        one.Change(1, "c", "a", "b");
        one.Change(2, "c", "a", "b", "d");
        two.Change(3, "b", "a", "c");
        two.Change(4, "b", "a", "c", "e");

        Assert.Equal(["b", "a", "c", "e", "d"], Settle(5, one, two));
    }

    /// <summary>The pieces taken off and put back before the order was changed are not new to it: they stand as it says.</summary>
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void The_order_changed_last_holds_for_pieces_the_other_took_off_and_put_back_before_it(bool oneFirst)
    {
        (Ipad one, Ipad two) = Shared("a", "b", "c", "d");
        two.Change(1);
        two.Change(2, "a", "b", "c", "d");
        one.Change(5, "d", "c", "b", "a");

        Assert.Equal(["d", "c", "b", "a"], oneFirst ? Settle(6, one, two) : Settle(6, two, one));
    }

    [Fact]
    public void A_piece_taken_off_and_put_again_goes_to_the_end_on_both()
    {
        (Ipad one, Ipad two) = Shared("a", "b", "c");
        one.Change(1, "b", "c");
        one.Change(2, "b", "c", "a");

        Assert.Equal(["b", "c", "a"], Settle(3, one, two));
    }

    [Fact]
    public void A_stack_emptied_on_one_keeps_what_the_other_put_meanwhile()
    {
        (Ipad one, Ipad two) = Shared("a", "b");
        two.Change(1, "a", "b", "c");
        one.Change(2);

        Assert.Equal(["c"], Settle(3, two, one));
    }

    [Fact]
    public void Two_stacks_that_never_met_are_united_without_repeats_and_lose_nothing()
    {
        Ipad one = new("a", "b"), two = new("c", "b", "d");
        // Taken off One before the iPads ever met: it is on Two's stack, so it stays.
        one.Change(-5, "a", "b", "d");
        one.Change(-4, "a", "b");
        one.Link(-3, "list_1");
        one.Sync(_server, 1);
        Assert.Equal("list_1", _server.Stack.Playlist);

        Assert.Equal(["a", "b", "c", "d"], Settle(2, two, one));
        Assert.Null(_server.Stack.Playlist);
    }

    [Fact]
    public void A_first_meeting_keeps_a_piece_still_seen_here_that_was_taken_off_online()
    {
        (Ipad one, _) = Shared("a", "b");
        one.Change(5, "a");
        one.Sync(_server, 6);
        Ipad three = new("b");

        Assert.Equal(["a", "b"], Settle(5, three, one));
    }

    [Fact]
    public void The_playlist_of_the_stack_is_the_one_named_last_and_an_empty_stack_has_none()
    {
        (Ipad one, Ipad two) = Shared("a", "b");
        one.Link(1, "list_1");
        two.Link(2, "list_2");
        Settle(3, one, two);
        Assert.Equal("list_2", one.Stack.Playlist);

        // Each leaves one piece, and together nothing is left.
        one.Change(4, "a");
        two.Change(4, "b");
        Assert.Empty(Settle(5, one, two));
        Assert.Null(one.Stack.Playlist);
    }

    [Fact]
    public void A_clock_years_ahead_does_not_outdo_the_later_actions()
    {
        (Ipad one, Ipad two) = Shared("a", "b");
        one.Change(5_000_000, "a");
        one.Sync(_server, 1);
        Assert.Equal(Ipad.At(1), _server.Stack.Removed[0].At);

        two.Sync(_server, 2);
        two.Change(3, "a", "b");
        Assert.Equal(["a", "b"], Settle(4, two, one));
    }

    [Fact]
    public void A_piece_known_by_another_id_before_is_one_piece()
    {
        var here = new SharedStack { Pieces = [new("new", Ipad.At(1)), new("b", Ipad.At(1))] };
        var online = new SharedStack { Pieces = [new("old", Ipad.At(0)), new("b", Ipad.At(0))] };

        StackResolution resolved = StackMerge.Resolve(here, online, known: true, Ipad.At(2), new Dictionary<string, string> { ["old"] = "new" });

        Assert.Equal(["new", "b"], resolved.Kept.Pieces.Select(static piece => piece.Id));
        Assert.True(resolved.Upload);
    }

    [Fact]
    public void A_later_builds_copy_online_is_left_alone_and_the_stack_here_stays()
    {
        var here = new SharedStack { Pieces = [new("a", Ipad.At(1))] };
        var online = new SharedStack { Pieces = [new("b", Ipad.At(0))], Newer = new NewerFile(2, 1) };

        StackResolution resolved = StackMerge.Resolve(here, online, known: true, Ipad.At(2), new Dictionary<string, string>());

        Assert.Equal(new StackResolution(here, Upload: false, ReadOnly: true), resolved);
    }

    [Fact]
    public void An_empty_stack_is_not_sent_where_there_is_none()
    {
        new Ipad().Sync(_server, 1);

        Assert.Null(_server.File);
    }

    /// <summary>Three iPads change their stacks at random, offline and online: they come to one stack, and no piece put last is gone.</summary>
    [Fact]
    public void Three_ipads_changing_at_random_always_come_to_one_stack_by_the_last_actions()
    {
        for (int seed = 0; seed < 200; seed++)
        {
            var random = new Random(seed);
            _server.File = null;
            Ipad[] ipads = [new("a", "b"), new(), new()];
            Array.ForEach(ipads, ipad => ipad.Sync(_server, 0));
            Dictionary<string, bool> last = new() { ["a"] = true, ["b"] = true };
            for (int minute = 1; minute < 40; minute++)
            {
                Ipad ipad = ipads[random.Next(3)];
                List<string> ids = [.. ipad.Ids];
                string piece = ((char)('a' + random.Next(8))).ToString();
                switch (random.Next(4))
                {
                    case 0:
                        ipad.Sync(_server, minute);
                        continue;
                    case 1 when ids.Remove(piece):
                        last[piece] = false;
                        break;
                    case 2 when ids.Remove(piece):
                        ids.Insert(random.Next(ids.Count + 1), piece);
                        break;
                    case 3 when !ids.Contains(piece):
                        ids.Insert(random.Next(ids.Count + 1), piece);
                        last[piece] = true;
                        break;
                }

                ipad.Change(minute, [.. ids]);
            }

            Assert.Equal(last.Where(static each => each.Value).Select(static each => each.Key).Order(), Settle(50, ipads).Order());
        }
    }
}