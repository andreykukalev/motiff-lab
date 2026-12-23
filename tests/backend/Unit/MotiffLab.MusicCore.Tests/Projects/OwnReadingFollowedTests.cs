using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.OwnReadingTests;
using static MotiffLab.MusicCore.Tests.Performance.ReadingCarryTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The musician's own reading when other Notes become the working ones (decision record 0046): what is there is found by its
/// bars, what is not waits with the notes it was set on and comes back with them, and nothing ever leaves the file.
/// </summary>
public class OwnReadingFollowedTests
{
    private const int Bar = 4 * 480;

    /// <summary>Seven bars of their own, and a passage of two bars that comes again, each time with its own ending.</summary>
    private static readonly string[] s_song = ["C4 E4 G4 C5", "D4 F4 A4 D5", "B4 A4 G4 F4", "E5 D5 C5 B4", "G4 G4 A4 A4", "F5 E5 F5 D5", "C5 G4 E4 C4"];

    private static readonly string[] s_repeats = ["C4 E4 G4 C5", "D4 F4 A4 D5", "B4 A4 G4 F4", "C4 E4 G4 C5", "D4 F4 A4 D5", "B4 D5 C5 C5"];

    private static string Xml(IEnumerable<string> bars) => string.Join(" | ", bars);

    private static OwnReading Swapped(Project project, out FollowedWork followed)
    {
        Project swapped = project.MakeWorking("n_2", out FollowedWork? told);
        followed = told!;
        Assert.Equal(swapped.OwnReading, ProjectFile.Read(ProjectFile.Write(swapped)).OwnReading);
        return swapped.OwnReading;
    }

    /// <summary>A chord, a key and a section on each stretch between <paramref name="edges"/> (bars, those inside <paramref name="on"/> ticks further), all alike or each its own.</summary>
    private static OwnReading Tiled(int[] edges, bool alike, int on = 0)
    {
        int At(int edge) => (edge * Bar) + (edge > 0 && edge < edges[^1] ? on : 0);
        (int From, int To)[] stretches = [.. edges.Zip(edges.Skip(1), (from, to) => (At(from), At(to)))];
        return OwnReading.Of(
            stretches.Select((each, i) => Chord(each.From, each.To, alike ? 'E' : "CDE"[i])),
            stretches.Select((each, i) => new OwnKey(new Tick(each.From), new MusicalKey(i, KeyMode.Major))),
            stretches.Select((each, i) => Section(each.From, each.To, alike ? "Куплет" : $"{i}")));
    }

    /// <summary>Every way to part <paramref name="bars"/> bars in up to three stretches.</summary>
    private static IEnumerable<int[]> Partings(int bars) =>
        from first in Enumerable.Range(0, bars)
        from last in Enumerable.Range(first + 1, bars - first)
        select new[] { 0, first, last, bars }.Distinct().ToArray();

    /// <summary>The song's bars left by each choice of them, the whole and none apart.</summary>
    private static IEnumerable<int[]> Left(int bars) =>
        Enumerable.Range(1, (1 << bars) - 2).Select(chosen => Enumerable.Range(0, bars).Where(bar => (chosen >> bar & 1) == 1).ToArray());

    /// <summary>The notes named by a letter for each bar they have, each pair matched once.</summary>
    private sealed class Library(string[] song)
    {
        private readonly Dictionary<string, ImportedPiece> _pieces = new(StringComparer.Ordinal);
        private readonly Dictionary<(string, string), ReadingMatch> _matches = [];

        public string Name(IEnumerable<int> bars) => string.Concat(bars.Select(static bar => (char)('0' + bar)));

        private ImportedPiece Piece(string name) => _pieces.TryGetValue(name, out ImportedPiece? piece) ? piece
            : _pieces[name] = Reading(Xml(name.Select(bar => song[bar - '0'])));

        public FollowedReading Move(OwnReading own, string was, string now) =>
            FollowedReading.Of(own, was, now, new Tick(was.Length * Bar), (notes, span) => Match(notes, now).Music(span));

        private ReadingMatch Match(string from, string to) =>
            _matches.TryGetValue((from, to), out ReadingMatch? match) ? match : _matches[(from, to)] = new ReadingMatch(Piece(from), Piece(to));
    }

    /// <summary>The reading in one line by bars, so a failure of the walk says what went wrong.</summary>
    private static string Text(OwnReading own)
    {
        static string Bars(TickSpan span) => $"{(double)span.Onset.Value / Bar}-{(double)span.End.Value / Bar}";
        return string.Join(", ", own.Chords.Select(static chord => $"{chord.Symbol} {Bars(chord.Span)}")
            .Concat(own.Keys.Select(static key => $"key {key.Key.Fifths} {(double)key.From.Value / Bar}"))
            .Concat(own.Sections.Select(static section => $"«{section.Name}» {Bars(section.Span)}"))
            .Concat(own.Waiting.Select(static word => $"{word.GetType().Name} waits on {Bars(word.Home!.Span)} of {word.Home.Notes}")));
    }

    private static void Back(OwnReading own, OwnReading back, string through) =>
        Assert.True(own.Equals(back), $"Through {through}: {Text(own)}\nis back as {Text(back)}");

    /// <summary>Everything the musician said that is found or waits: a chord and a section by their words, a key by its signature.</summary>
    private static HashSet<object?> Said(OwnReading own) =>
    [
        .. own.Chords.Select(static chord => chord.Symbol), .. own.Keys.Select(static key => (object)key.Key), .. own.Sections.Select(static section => section.Name),
        .. own.Waiting.Select(static word => word switch { OwnChord chord => chord.Symbol, OwnKey key => (object)key.Key, OwnSection section => section.Name, _ => null }),
    ];

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Whatever_bars_the_other_notes_have_not_each_place_lies_on_its_own_or_waits_and_all_is_back_with_the_first_notes(bool alike)
    {
        var library = new Library(s_song);
        string all = library.Name(Enumerable.Range(0, s_song.Length));
        foreach (int[] left in Left(s_song.Length))
        {
            foreach (int[] edges in Partings(s_song.Length))
            {
                OwnReading own = Tiled(edges, alike);
                OwnReading moved = library.Move(own, all, library.Name(left)).Reading;

                // Each stretch over those of its bars that are there, whichever they are.
                TickSpan[] expected = [.. edges.Zip(edges.Skip(1), (from, to) => left.Select(static (bar, at) => (bar, at)).Where(each => each.bar >= from && each.bar < to).Select(static each => each.at).ToArray())
                    .Where(static bars => bars.Length > 0).Select(static bars => Span(bars[0] * Bar, (bars[^1] + 1) * Bar))];
                Assert.Equal(expected, moved.Chords.Select(static chord => chord.Span));
                Assert.Equal(expected, moved.Sections.Select(static section => section.Span));
                Assert.Equal(expected.Select(static span => span.Onset), moved.Keys.Select(static key => key.From));
                Back(own, library.Move(moved, library.Name(left), all).Reading, library.Name(left));
            }
        }
    }

    [Fact]
    public void Through_any_two_other_notes_and_back_nothing_is_lost()
    {
        const int bars = 5;
        var library = new Library(s_song);
        string all = library.Name(Enumerable.Range(0, bars));
        string[] others = [.. Left(bars).Select(library.Name)];
        foreach (int[] edges in Partings(bars))
        {
            OwnReading own = Tiled(edges, alike: false);
            foreach (string first in others)
            {
                OwnReading there = library.Move(own, all, first).Reading;
                foreach (string second in others)
                {
                    OwnReading further = library.Move(there, first, second).Reading;
                    Assert.True(Said(own).SetEquals(Said(further)));
                    Back(own, library.Move(further, second, all).Reading, $"{first}, {second}");
                }
            }
        }
    }

    [Theory]
    [InlineData(0)]
    [InlineData(Bar / 2)]
    public void Where_bars_come_again_with_another_ending_nothing_is_lost_either(int insideTheBar)
    {
        var library = new Library(s_repeats);
        string all = library.Name(Enumerable.Range(0, s_repeats.Length));
        foreach (int[] left in Left(s_repeats.Length))
        {
            foreach (int[] edges in Partings(s_repeats.Length))
            {
                OwnReading own = Tiled(edges, alike: false, insideTheBar);
                OwnReading moved = library.Move(own, all, library.Name(left)).Reading;
                Assert.True(Said(own).SetEquals(Said(moved)));
                Assert.All(moved.Chords, chord => Assert.Contains(
                    s_repeats[left[chord.Span.Onset.Value / Bar]], s_repeats.Where((_, bar) => chord.Home!.Span.Overlaps(Span(bar * Bar, (bar + 1) * Bar)))));
                Back(own, library.Move(moved, library.Name(left), all).Reading, library.Name(left));
            }
        }
    }

    /// <summary>How many of the four quarters two bars have alike.</summary>
    private static int Alike(string one, string other) => one.Split(' ').Zip(other.Split(' ')).Count(static quarters => quarters.First == quarters.Second);

    [Fact]
    public void Among_bars_that_share_notes_with_other_music_put_in_a_place_lies_on_its_own_bar_or_waits()
    {
        // The seed is fixed, so the pieces are the same every time.
#pragma warning disable CA5394
        var random = new Random(1);
        string[] pitches = ["C4", "D4", "E4", "F4", "G4", "A4", "C5", "D5"];
        string AnyBar() => random.Next(8) == 0 ? "- - - -" : string.Join(' ', Enumerable.Range(0, 4).Select(_ => pitches[random.Next(8)]));
        int there = 0, found = 0;
        for (int run = 0; run < 400; run++)
        {
            string[] song = [.. Enumerable.Range(0, 6).Select(_ => AnyBar())];
            // Each bar stays, goes, or has other music in its place; one more at the end, so the notes are never silent.
            string[] other = [.. song.Select(bar => random.Next(6) switch { 0 or 1 => null, 2 => AnyBar(), _ => bar }).OfType<string>().Append("F5 E5 F5 E5")];
#pragma warning restore CA5394
            var library = new Library([.. song, .. other]);
            string first = "012345", second = library.Name(Enumerable.Range(song.Length, other.Length));
            OwnReading own = OwnReading.Of(song.Select(static (_, bar) => Chord(bar * Bar, (bar + 1) * Bar, "CDEFGA"[bar])), [], []);

            OwnReading moved = library.Move(own, first, second).Reading;

            foreach (OwnChord chord in moved.Chords)
            {
                string its = song[chord.Home!.Span.Onset.Value / Bar], on = other[chord.Span.Onset.Value / Bar];
                Assert.True(Alike(its, on) > 2 && (its == on || !other.Contains(its)), $"{its} lies on {on}: {Xml(song)} in {Xml(other)}");
            }

            // A bar of rests says little of where it is, so only bars with notes are counted.
            bool Sounds(string bar) => bar[0] != '-' && other.Contains(bar);
            there += song.Count(Sounds);
            found += moved.Chords.Count(chord => Sounds(song[chord.Home!.Span.Onset.Value / Bar]));
            Back(own, library.Move(moved, second, first).Reading, second);
        }

        Assert.True(found > there * 95 / 100, $"{found} found of {there}");
    }

    [Theory]
    [InlineData("E4 D5 A4 C4 | C4 C5 F5 D5 | D5 A4 E4 E5 | C5 E4 C4 D5", "D5 A4 E4 E5", 3)]
    [InlineData("C4 E4 G4 C5 | - - - - | B4 A4 G4 F4", "C4 E4 G4 C5 | F4 D4 F4 D4 | B4 A4 G4 F4", 1, 3)]
    [InlineData("C4 E4 G4 C5 | - - - - | B4 A4 G4 F4", "C4 E4 G4 C5 | - - - - | B4 A4 G4 F4", 1, 2, 3)]
    public void A_bar_that_is_there_is_its_own_places_and_one_that_is_not_gives_its_places_none(string song, string other, params int[] there)
    {
        int bars = song.Count(static letter => letter == '|') + 1;
        Project project = FollowedWorkTests.Piece(song, other) with
        {
            OwnReading = OwnReading.Of(
                Enumerable.Range(0, bars).Select(static bar => Chord(bar * Bar, (bar + 1) * Bar, "CDEF"[bar])), [],
                Enumerable.Range(0, bars).Select(static bar => Section(bar * Bar, (bar + 1) * Bar, $"{bar + 1}"))),
        };

        OwnReading own = Swapped(project, out _);

        Assert.Equal(there.Select(static bar => $"{bar}"), own.Sections.Select(static section => section.Name));
        Assert.Equal(there.Select(static bar => $"{"CDEF"[bar - 1]}"), own.Chords.Select(static chord => chord.Symbol));
        Assert.Equal(2 * (bars - there.Length), own.Waiting.Count);
    }

    /// <summary>The words of the reading said of these notes, whichever they were set on.</summary>
    private static OwnReading Here(OwnReading own) => OwnReading.Of(
        own.Chords.Select(static chord => chord with { Home = null }), own.Keys.Select(static key => key with { Home = null }), own.Sections.Select(static section => section.On(section.Span)));

    private static OwnHome Set(int from, int to) => new("n_1", Span(from, to));

    [Fact]
    public void The_reading_moves_with_its_bars_into_other_notes_and_back()
    {
        Project project = FollowedWorkTests.Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5") with
        {
            OwnReading = OwnReading.Of(
                [Chord(Bar, 2 * Bar, 'E')],
                [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Major))],
                [Section(480, 2 * Bar, "Тема")]),
        };

        Project swapped = project.MakeWorking("n_2", out _);

        // The key of the whole piece stays the whole piece's.
        Assert.Equal(
            OwnReading.Of(
                [Chord(2 * Bar, 3 * Bar, 'E')],
                [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(2 * Bar), new MusicalKey(0, KeyMode.Major))],
                [Section(Bar + 480, 3 * Bar, "Тема")]),
            Here(swapped.OwnReading));
        Assert.Equal(project.OwnReading, swapped.MakeWorking("n_1", out _).OwnReading);
    }

    [Fact]
    public void A_place_whose_bars_the_new_notes_have_not_waits_with_the_notes_until_now_and_is_told()
    {
        // Bars 2 and 3 are not in the other notes; bar 4 has its own.
        Project project = FollowedWorkTests.Piece(Xml(s_song[..4]), Xml([s_song[0], s_song[3]])) with
        {
            OwnReading = OwnReading.Of(
                [Chord(Bar, 2 * Bar, 'D'), Chord(3 * Bar, 4 * Bar, 'F')],
                [new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(3 * Bar), new MusicalKey(-1, KeyMode.Major))],
                [Section(Bar, 2 * Bar, "Two"), Section(3 * Bar, 4 * Bar, "Four")]),
        };

        OwnReading own = Swapped(project, out FollowedWork followed);

        Assert.Equal(
            OwnReading.Of([Chord(Bar, 2 * Bar, 'F')], [new OwnKey(new Tick(Bar), new MusicalKey(-1, KeyMode.Major))], [Section(Bar, 2 * Bar, "Four")]),
            Here(own));
        Assert.Equal(
            [
                Chord(Bar, 2 * Bar, 'D') with { Home = Set(Bar, 2 * Bar) },
                new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Minor)) { Home = Set(Bar, 3 * Bar) },
                Section(Bar, 2 * Bar, "Two") with { Home = Set(Bar, 2 * Bar) },
            ],
            own.Waiting);
        Assert.Equal((0, 3), (followed.Near, followed.Waits));
        Assert.Equal("your chords, keys and sections not found here, kept with the notes before: 3", followed.Text(Words.English));
        Assert.Equal("ваши аккорды, тональности и разделы, которых здесь не нашлось, ждут прежних нот: 3", followed.Text(Words.Russian));
    }

    [Fact]
    public void A_place_that_begins_or_ends_in_a_bar_the_new_notes_have_not_is_told_as_near_and_knows_where_it_was_set()
    {
        Project project = FollowedWorkTests.Piece(Xml(s_song), Xml(s_song[..5])) with { OwnReading = OwnReading.None.WithSection(Section(3 * Bar, 7 * Bar, "Coda")) };

        OwnReading own = Swapped(project, out FollowedWork followed);

        Assert.Equal([Section(3 * Bar, 5 * Bar, "Coda") with { Home = Set(3 * Bar, 7 * Bar) }], own.Sections);
        Assert.Empty(own.Waiting);
        Assert.Equal((1, 0), (followed.Near, followed.Waits));
        Assert.Equal([4], followed.NearBars);
    }

    [Fact]
    public void What_the_musician_took_away_or_set_since_in_the_other_notes_is_theirs_too_with_the_first()
    {
        Project project = FollowedWorkTests.Piece(Xml(s_song), Xml(s_song[..5])) with
        {
            OwnReading = OwnReading.Of([Chord(6 * Bar, 7 * Bar, 'E')], [new OwnKey(new Tick(5 * Bar), new MusicalKey(1, KeyMode.Major))], [Section(0, Bar, "Intro"), Section(3 * Bar, 7 * Bar, "Coda")]),
        };
        Project swapped = project.MakeWorking("n_2", out _);
        OwnReading there = swapped.OwnReading;

        OwnReading back = (swapped with { OwnReading = there.WithoutSection(there.Sections[1]).WithChord(Chord(Bar, 2 * Bar, 'A')) }).MakeWorking("n_1", out _).OwnReading;

        Assert.Equal([Section(0, Bar, "Intro")], back.Sections);
        Assert.Equal([Chord(Bar, 2 * Bar, 'A') with { Home = new("n_2", Span(Bar, 2 * Bar)) }, Chord(6 * Bar, 7 * Bar, 'E')], back.Chords);
        Assert.Equal(project.OwnReading.Keys, back.Keys);
        // One key named for the whole piece takes the place of the one that waits, and no key at all of every one.
        Assert.Empty(there.InKey(new MusicalKey(0, KeyMode.Minor)).Waiting.OfType<OwnKey>());
        Assert.Single(there.WithoutKey(null).Waiting);
    }

    [Fact]
    public void What_was_set_on_these_very_notes_lies_there_first_and_one_with_no_room_waits_on()
    {
        OwnReading own = OwnReading.None.WithChord(Chord(0, 2 * Bar, 'A')) with { Waiting = [Chord(Bar, 2 * Bar, 'E') with { Home = Set(Bar, 2 * Bar) }] };

        FollowedReading back = FollowedReading.Of(own, "n_2", "n_1", new Tick(2 * Bar), static (_, _) => new HeardPlace(Span(0, 3 * Bar), true, true));

        Assert.Equal([Chord(0, Bar, 'A'), Chord(Bar, 2 * Bar, 'E'), Chord(2 * Bar, 3 * Bar, 'A')], Here(back.Reading).Chords);
        // In two parts here, it is one again where it was set.
        Assert.Equal([Chord(0, 2 * Bar, 'A')], FollowedReading.Of(back.Reading, "n_1", "n_2", new Tick(3 * Bar), static (_, _) => null).Reading.Chords);

        FollowedReading covered = FollowedReading.Of(own, "n_2", "n_3", new Tick(2 * Bar), static (_, _) => new HeardPlace(Span(0, Bar), true, true));

        Assert.Equal([Chord(0, Bar, 'A')], Here(covered.Reading).Chords);
        Assert.Equal((own.Waiting[0], 0), (Assert.Single(covered.Reading.Waiting), covered.Waits));
    }

    [Fact]
    public void What_waits_is_found_in_third_notes_too_and_goes_only_with_its_own()
    {
        Project project = FollowedWorkTests.Piece(Xml(s_song), Xml(s_song[..5]))
            .AddNotes(new OtherNotes("n_3", "c.musicxml", ReadingXml(Xml(s_song[4..])), new NotesProvenance(NotesProvenance.Import))) with
        {
            OwnReading = OwnReading.None.WithChord(Chord(6 * Bar, 7 * Bar, 'E')),
        };
        Project second = project.MakeWorking("n_2", out _);

        OwnReading third = second.MakeWorking("n_3", out _).OwnReading;

        Assert.Equal([Chord(2 * Bar, 3 * Bar, 'E') with { Home = Set(6 * Bar, 7 * Bar) }], third.Chords);
        Assert.Empty(third.Waiting);
        Assert.Single(second.DeleteNotes("n_3").OwnReading.Waiting);
        Assert.True(second.DeleteNotes("n_1").OwnReading.IsEmpty);
        // What is found stays where it lies, though the notes it was set on are gone.
        Project here = second.MakeWorking("n_3", out _);
        Assert.Equal([Chord(2 * Bar, 3 * Bar, 'E')], here.DeleteNotes("n_1").OwnReading.Chords);
    }

    [Fact]
    public void The_whole_pieces_key_stays_at_its_start_unless_the_music_of_another_key_now_starts_it()
    {
        var major = new MusicalKey(0, KeyMode.Major);
        Project project = FollowedWorkTests.Piece(Xml(s_song[..3]), Xml(s_song[1..3])) with
        {
            OwnReading = OwnReading.Of([], [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(Bar), major)], []),
        };

        OwnReading own = Swapped(project, out FollowedWork followed);

        Assert.Equal([new OwnKey(Tick.Zero, major)], Here(own).Keys);
        Assert.Equal((0, 1), (followed.Near, followed.Waits));
        Assert.Equal([new OwnKey(Tick.Zero, major)], Here(Swapped(project with { OwnReading = OwnReading.None.InKey(major) }, out _)).Keys);
    }

    [Fact]
    public void A_page_put_in_moves_what_waits_with_the_same_notes()
    {
        OwnReading own = OwnReading.Of([Chord(Bar, 2 * Bar, 'E')], [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(Bar), new MusicalKey(1, KeyMode.Major))], []) with
        {
            Waiting = [Section(Bar, 2 * Bar, "A") with { Home = Set(Bar, 2 * Bar) }, Section(Bar, 2 * Bar, "B") with { Home = new("n_2", Span(Bar, 2 * Bar)) }],
        };

        OwnReading moved = FollowedReading.Inserted(own, "n_1", static span => new TickSpan(new Tick(span.Onset.Value + Bar), span.Duration));

        Assert.Equal([Chord(2 * Bar, 3 * Bar, 'E')], moved.Chords);
        Assert.Equal([Tick.Zero, new Tick(2 * Bar)], moved.Keys.Select(static key => key.From));
        Assert.Equal([Section(2 * Bar, 3 * Bar, "A") with { Home = Set(2 * Bar, 3 * Bar) }, own.Waiting[1]], moved.Waiting);
    }
}