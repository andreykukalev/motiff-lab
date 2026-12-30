using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Tests.Events;

/// <summary>The names the piano roll writes on its rows and notes (0018 section 4): spelled for the key, as letters or as Russian syllables.</summary>
public class NoteNamesTests
{
    [Theory]
    [InlineData(60, 0, "C4")]
    [InlineData(66, 1, "F♯4")]
    [InlineData(66, -6, "G♭4")]
    [InlineData(75, 0, "D♯5")]
    [InlineData(70, -1, "B♭4")]
    [InlineData(21, 0, "A0")]
    [InlineData(59, -7, "C♭4")]
    public void Letters_spell_for_the_key_as_the_score_does(int pitch, int fifths, string name) =>
        Assert.Equal(name, NoteNames.Name(pitch, fifths, NoteNaming.Letters));

    [Theory]
    [InlineData(60, 0, "до¹")]
    [InlineData(72, 0, "до²")]
    [InlineData(108, 0, "до⁵")]
    [InlineData(57, 0, "ля")]
    [InlineData(48, 0, "до")]
    [InlineData(45, 0, "Ля")]
    [InlineData(33, 0, "Ля₁")]
    [InlineData(21, 0, "Ля₂")]
    [InlineData(66, 1, "фа♯¹")]
    [InlineData(66, -6, "соль♭¹")]
    [InlineData(75, 0, "ре♯²")]
    [InlineData(59, -7, "до♭¹")]
    public void Syllables_mark_the_octave_as_Russian_schools_write_it(int pitch, int fifths, string name) =>
        Assert.Equal(name, NoteNames.Name(pitch, fifths, NoteNaming.Syllables));

    [Theory]
    [InlineData(60, 0, nameof(NoteNaming.Letters), "C")]
    [InlineData(66, -6, nameof(NoteNaming.Letters), "G♭")]
    [InlineData(45, 0, nameof(NoteNaming.Syllables), "ля")]
    [InlineData(75, 0, nameof(NoteNaming.Syllables), "ре♯")]
    [InlineData(70, -1, nameof(NoteNaming.LatinSyllables), "si♭")]
    [InlineData(70, -1, nameof(NoteNaming.Letters), "B♭")]
    public void Without_the_octave_a_name_is_the_spelled_step_alone(int pitch, int fifths, string naming, string name) =>
        Assert.Equal(name, NoteNames.Name(pitch, fifths, Enum.Parse<NoteNaming>(naming), octave: false));

    [Fact]
    public void Notes_are_letters_in_either_language_until_syllables_are_chosen()
    {
        Assert.Equal(NoteNaming.Syllables, Words.NamingOf("syllables", TextLanguage.Russian));
        Assert.Equal(NoteNaming.Letters, Words.NamingOf("auto", TextLanguage.Russian));
        Assert.Equal(NoteNaming.Letters, Words.NamingOf("letters", TextLanguage.Russian));
        Assert.Equal(NoteNaming.LatinSyllables, Words.NamingOf("syllables", TextLanguage.English));
        Assert.Equal(NoteNaming.Letters, Words.NamingOf(null, TextLanguage.Russian));
    }

    [Fact]
    public void The_naming_setting_is_letters_by_default()
    {
        var setting = MotiffLab.MusicCore.Settings.SettingsCatalogue.Get(Words.NotesSetting);
        Assert.Equal("letters", setting.Default);
        Assert.Equal(["letters", "syllables"], setting.Choices);
    }

    [Theory]
    [InlineData(60, "первая октава")]
    [InlineData(59, "малая октава")]
    [InlineData(21, "субконтроктава")]
    public void The_octave_is_named_in_words(int pitch, string russian)
    {
        Assert.Equal(russian, NoteNames.OctaveOf(pitch, Words.Russian));
        Assert.Equal($"octave {(pitch / 12) - 1}", NoteNames.OctaveOf(pitch, Words.English));
    }

    [Fact]
    public void A_key_outside_the_piano_or_the_signatures_is_refused()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => NoteNames.Name(128, 0, NoteNaming.Letters));
        Assert.Throws<ArgumentOutOfRangeException>(() => NoteNames.Name(60, 8, NoteNaming.Letters));
    }
}