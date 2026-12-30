using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>The hints to a stretch of a recording (brief 4.13.11), from the notes heard in it: each rule, and what is said of it.</summary>
public class RecordingHintsTests
{
    private const int Loud = 80;

    /// <summary>Four broken chords a second apart, Am, E, Am, E, each a bass and its chord: A minor with its G sharp.</summary>
    private static readonly HeardKey[] s_minor =
    [
        .. Chord(0, 45, 57, 60, 64), .. Chord(1000, 40, 56, 59, 64), .. Chord(2000, 45, 57, 60, 64), .. Chord(3000, 40, 56, 59, 64),
    ];

    private static HeardKey Key(int key, long at, long length = 400, int velocity = Loud) => new(key, at, at + length, velocity);

    private static IEnumerable<HeardKey> Chord(long at, params int[] keys) => keys.Select((key, index) => Key(key, at + (index * 100)));

    private static RecordingHints Hints(IEnumerable<HeardKey> heard, long end = 4000, OwnSoundName[]? names = null, int? chosen = null) =>
        RecordingHints.Of(heard, 0, end, names ?? [], chosen);

    [Fact]
    public void A_stretch_with_no_notes_has_no_hints()
    {
        RecordingHints hints = Hints([Key(60, 5000), Key(60, -31)]);
        Assert.Null(hints.RegionIn(Words.English));
        Assert.Null(hints.FirstIn(Words.English));
        Assert.Null(hints.HomeIn(Words.English));
        Assert.Null(hints.BassIn(Words.English));
    }

    [Fact]
    public void The_region_is_wider_than_the_notes_and_ends_on_white_keys()
    {
        // 40 less 3 is C♯, and 64 and 3 is G.
        Assert.Equal(new HintRegion(36, 67, null), Hints(s_minor).Region);
        Assert.Equal("Похоже, между C и G, около 3 октав", Hints(s_minor).RegionIn(Words.Russian)?.Text);
        Assert.Equal("Probably between G and F, about an octave", Hints([Key(58, 0), Key(62, 100)]).RegionIn(Words.English)?.Text);
        Assert.Equal(new HintRegion(21, 108, null), Hints([Key(22, 0), Key(107, 100)]).Region);
    }

    [Theory]
    [InlineData(300, 40, true)]
    [InlineData(301, 40, false)]
    [InlineData(300, 41, false)]
    public void A_lone_short_soft_key_far_from_the_rest_is_told_apart(long length, int velocity, bool echo)
    {
        HintRegion region = Hints([.. s_minor, Key(88, 2000, length, velocity)]).Region!;
        Assert.Equal(echo ? new HintRegion(36, 67, 88) : new HintRegion(36, 91, null), region);
        Assert.Equal(echo, Hints([.. s_minor, Key(88, 2000, length, velocity)]).RegionIn(Words.Russian)!.Value.Why.Contains("призвук", StringComparison.Ordinal));
        Assert.Equal(!echo, Hints([.. s_minor, Key(88, 2000, length, velocity)]).Basses!.Places[2].ChordKeys.Contains(88));
    }

    [Fact]
    public void The_first_sound_is_every_key_struck_together()
    {
        Assert.Equal([45], Hints(s_minor).First);
        RecordingHints chord = Hints([Key(64, 20), Key(48, 0), Key(55, 45), Key(72, 90)]);
        Assert.Equal([48, 55, 64], chord.First);
        Assert.Equal("Похоже, внизу C, наверху E", chord.FirstIn(Words.Russian)?.Text);
    }

    [Fact]
    public void The_home_is_named_with_what_it_stands_on()
    {
        RecordingHints hints = Hints(s_minor);
        Assert.Equal([0, 4, 8, 9, 11], hints.Home!.Classes);
        Assert.Equal(9, hints.Tonic);
        Assert.Equal(new HintWords("Звучат 5 клавиш из 12. Похоже на ля минор", "Бас возвращается на A, рядом звучит G♯."), hints.HomeIn(Words.Russian));
        Assert.Equal("5 keys of 12 sound. Probably A minor", hints.HomeIn(Words.English)?.Text);
    }

    [Fact]
    public void Two_homes_that_fit_alike_are_both_told_and_the_musician_chooses()
    {
        // G, A, B, C lie in C major and in G major alike.
        HeardKey[] heard = [Key(67, 0), Key(69, 500), Key(71, 1000), Key(72, 1500)];
        RecordingHints open = Hints(heard);
        Assert.Null(open.Tonic);
        Assert.Equal([0, 7], open.Home!.Rivals.Select(static key => key.TonicPitchClass).Order());
        Assert.StartsWith("Звучат 4 клавиши из 12. Дом неясен: ", open.HomeIn(Words.Russian)!.Value.Text, StringComparison.Ordinal);

        RecordingHints chosen = Hints(heard, chosen: 0);
        Assert.Equal(0, chosen.Tonic);
        Assert.Equal(2, chosen.Home!.Rivals.Count);
        Assert.Equal(new HintWords("Звучат 4 клавиши из 12. Дом C", "Так его назвали вы."), chosen.HomeIn(Words.Russian));
    }

    [Fact]
    public void Two_notes_say_nothing_of_a_home_and_even_ones_leave_it_unclear()
    {
        Assert.Null(Hints([Key(60, 0), Key(64, 500)]).Home);
        RecordingHints even = Hints(Enumerable.Range(60, 12).Select((key, index) => Key(key, index * 100)));
        Assert.Null(even.Tonic);
        Assert.Equal("Звучат 12 клавиш из 12. Дом неясен", even.HomeIn(Words.Russian)?.Text);
    }

    [Fact]
    public void The_bass_changes_where_its_pitch_class_does_each_with_its_chord()
    {
        RecordingHints hints = Hints(s_minor);
        Assert.Equal([(0, 45), (1000, 40), (2000, 45), (3000, 40)], hints.Basses!.Places.Select(static place => (place.StartMs, place.Key)));
        Assert.Equal([40, 56, 59, 64], hints.Basses.Places[1].ChordKeys);
        Assert.Equal("Похоже на аккорд E: E, G♯, B.", hints.ChordIn(hints.Basses.Places[1], Words.Russian));
        Assert.Equal("Похоже, в басу по очереди A, E, A, E", hints.BassIn(Words.Russian)?.Text);
    }

    [Fact]
    public void A_bass_with_too_little_over_it_has_no_chord()
    {
        RecordingHints hints = Hints([Key(45, 0), Key(57, 300), Key(64, 600)]);
        HintBass only = Assert.Single(hints.Basses!.Places);
        Assert.Null(only.Chord);
        Assert.Equal([45], only.ChordKeys);
        Assert.Equal("Похоже, в басу всё время A", hints.BassIn(Words.Russian)?.Text);
        Assert.Null(Hints([Key(60, 0), Key(64, 300)]).Basses);
    }

    [Fact]
    public void What_the_musician_named_is_theirs_and_the_home_stands_on_it()
    {
        OwnSoundName second = OwnSoundName.Read(1000, 2000, "E")!;
        RecordingHints hints = Hints(s_minor, names: [second]);
        Assert.Equal([0, 2000, 3000], hints.Basses!.Places.Select(static place => place.StartMs));
        Assert.EndsWith("Что подписали вы, остаётся вашим.", hints.BassIn(Words.Russian)!.Value.Why, StringComparison.Ordinal);
        Assert.False(hints.Home!.Own);
        Assert.Equal("Похоже, в басу по очереди A, E", hints.BassIn(Words.Russian)?.Text);

        RecordingHints whole = Hints(s_minor, names: [OwnSoundName.Read(0, 4000, "Em")!]);
        Assert.Equal(4, whole.Tonic);
        Assert.Empty(whole.Basses!.Places);
        Assert.Equal("Аккорды здесь подписали вы сами", whole.BassIn(Words.Russian)?.Text);
        Assert.Equal("Звучат 5 клавиш из 12. Дом E", whole.HomeIn(Words.Russian)?.Text);
    }

    [Theory]
    [InlineData("Am", 9, ChordQuality.Minor)]
    [InlineData(" F#m7 ", 6, ChordQuality.Minor7)]
    [InlineData("B♭", 10, ChordQuality.Major)]
    [InlineData("H7", 11, ChordQuality.Dominant7)]
    [InlineData("E/G♯", 4, ChordQuality.Major)]
    [InlineData("соль", 7, null)]
    [InlineData("Фа♯", 6, null)]
    [InlineData("си-бемоль", 10, null)]
    [InlineData("sol", 7, null)]
    public void A_name_that_is_a_chord_or_a_note_says_what_sounds(string name, int pitchClass, ChordQuality? quality)
    {
        OwnSoundName said = OwnSoundName.Read(0, 1000, name)!;
        Assert.Equal((pitchClass, quality), (said.PitchClass, said.Quality));
    }

    [Theory]
    [InlineData("Вступление")]
    [InlineData("am")]
    [InlineData("A тема")]
    [InlineData("до конца")]
    [InlineData("")]
    public void Any_other_name_says_nothing(string name) => Assert.Null(OwnSoundName.Read(0, 1000, name));
}