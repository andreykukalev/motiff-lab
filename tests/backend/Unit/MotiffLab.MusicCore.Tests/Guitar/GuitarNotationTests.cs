using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Tests.Facade;

using static MotiffLab.MusicCore.Tests.Guitar.GuitarFixtures;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>The guitar version written as MEI that Verovio 6.3 engraves (decision record 0038), and the facade's <c>guitar.view</c>.</summary>
public partial class GuitarNotationTests
{
    private static readonly BarRange s_firstBars = new(1, 4);

    private static GeneratedNotation Written(GuitarLevel level, GuitarDisplay display)
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(level, null, FingeringStrategy.Comfortable));
        return version.Notation(FurElise.Meter, FurElise.Keys.Select(key => new KeyChange(key.At, key.Fifths)), FurElise.End, display, "Für Elise", s_firstBars);
    }

    [GeneratedRegex("<tabGrp xml:id=\"tab-c_n_0003\" dur=\"16\"><note xml:id=\"tab-n_0003\" pname=\"e\" oct=\"4\" tab.course=\"1\" tab.fret=\"0\" />")]
    private static partial Regex FirstNoteInTheTab();

    [Fact]
    public void Both_writes_the_notes_an_octave_down_over_the_tablature_with_the_chord_names()
    {
        GeneratedNotation notation = Written(GuitarLevel.MelodyAndChords, GuitarDisplay.Both);

        Assert.Equal([Clef.Treble8, Clef.Tab], notation.Staves.Select(staff => staff.Clef));
        Assert.Contains("<staffGrp symbol=\"bracket\" bar.thru=\"false\">", notation.Mei, StringComparison.Ordinal);
        Assert.Contains("clef.shape=\"G\" clef.line=\"2\" clef.dis=\"8\" clef.dis.place=\"below\"", notation.Mei, StringComparison.Ordinal);
        Assert.Contains("lines=\"6\" notationtype=\"tab.guitar\" clef.shape=\"TAB\" clef.line=\"5\"", notation.Mei, StringComparison.Ordinal);
        Assert.Contains("<note xml:id=\"n_0003\" dur=\"16\" pname=\"e\" oct=\"4\" />", notation.Mei, StringComparison.Ordinal);
        Assert.Matches(FirstNoteInTheTab(), notation.Mei);
        Assert.Contains("<harm staff=\"1\" place=\"above\" tstamp=\"1\" type=\"inferred\"><rend fontstyle=\"italic\">Am</rend></harm>", notation.Mei, StringComparison.Ordinal);
        // Under the notes the tablature draws no note values: the rhythm is read from the notes.
        Assert.DoesNotContain("tabDurSym", notation.Mei, StringComparison.Ordinal);
    }

    [GeneratedRegex("xml:id=\"([^\"]+)\"")]
    private static partial Regex Ids();

    [Theory]
    [InlineData("MelodyAndChords", "Both")]
    [InlineData("MelodyAndBass", "Both")]
    [InlineData("MelodyAndBass", "Tab")]
    public void No_two_elements_share_an_id(string level, string display)
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(Enum.Parse<GuitarLevel>(level), null, FingeringStrategy.Comfortable));
        string mei = version.Notation(FurElise.Meter, FurElise.Keys.Select(key => new KeyChange(key.At, key.Fifths)), FurElise.End, Enum.Parse<GuitarDisplay>(display)).Mei;
        string[] ids = [.. Ids().Matches(mei).Select(match => match.Groups[1].Value)];

        Assert.NotEmpty(ids);
        Assert.Empty(ids.GroupBy(id => id).Where(group => group.Count() > 1).Select(group => group.Key));
    }

    [Fact]
    public void The_tablature_alone_draws_the_note_values_and_the_notes_alone_no_tablature()
    {
        GeneratedNotation tab = Written(GuitarLevel.MelodyAndBass, GuitarDisplay.Tab);
        GeneratedNotation notes = Written(GuitarLevel.Melody, GuitarDisplay.Notes);

        Assert.Equal([Clef.Tab], tab.Staves.Select(staff => staff.Clef));
        Assert.Contains("<tabDurSym />", tab.Mei, StringComparison.Ordinal);
        Assert.DoesNotContain("<rest", tab.Mei, StringComparison.Ordinal);
        Assert.Equal([Clef.Treble8], notes.Staves.Select(staff => staff.Clef));
        Assert.DoesNotContain("tabGrp", notes.Mei, StringComparison.Ordinal);
        Assert.DoesNotContain("<harm", notes.Mei, StringComparison.Ordinal);
    }

    [Fact]
    public void Guitar_view_answers_the_melody_with_no_capo_by_default()
    {
        var facade = new MusicCoreFacade();
        facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language":"ru"}""");

        JsonElement answer = FacadeCalls.Call(facade, "guitar.view", """{"bars":{"first":1,"last":2}}""");

        Assert.Equal("melody", answer.GetProperty("level").GetString());
        Assert.Equal(0, answer.GetProperty("capo").GetProperty("fret").GetInt32());
        Assert.True(answer.GetProperty("capo").GetProperty("auto").GetBoolean());
        Assert.Equal(0, answer.GetProperty("chords").GetArrayLength());
        JsonElement note = answer.GetProperty("notes")[0];
        Assert.Equal("n_0003", note.GetProperty("id").GetString());
        Assert.Equal(1, note.GetProperty("string").GetInt32());
        Assert.Equal(0, note.GetProperty("fret").GetInt32());
        Assert.StartsWith("Мелодия — верхний голос", answer.GetProperty("facts")[0].GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Equal("badRequest", FacadeCalls.Error(facade, "guitar.view", """{"capo":9}"""));
        Assert.Equal("badRequest", FacadeCalls.Error(facade, "guitar.view", """{"level":"chords"}"""));
    }
}