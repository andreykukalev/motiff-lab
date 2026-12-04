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

    [GeneratedRegex("<fing xml:id=\"([^\"]+)\" startid=\"#([^\"]+)\" staff=\"(\\d)\" place=\"(above|below)\" type=\"suggested\">(\\d)</fing>")]
    private static partial Regex Fing();

    /// <summary>Each <c>fing</c> of the MEI: the note it is by, its staff, its place and its finger.</summary>
    private static (string Note, string Staff, string Place, string Finger)[] Fingers(string mei) =>
        [.. Fing().Matches(mei).Select(static match => (match.Groups[2].Value, match.Groups[3].Value, match.Groups[4].Value, match.Groups[5].Value))];

    /// <summary>Für Elise's guitar version at the level, written as the display shows it with the left hand's fingers.</summary>
    private static (GuitarVersion Version, GuitarFingering Fingering, string Mei) Fingered(string level, string display)
    {
        GuitarVersion version = GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(Enum.Parse<GuitarLevel>(level), null, FingeringStrategy.Comfortable));
        GuitarFingering fingering = version.Fingering();
        return (version, fingering, version.Notation(FurElise.Meter, FurElise.Keys.Select(key => new KeyChange(key.At, key.Fifths)), FurElise.End, Enum.Parse<GuitarDisplay>(display), fingering: fingering).Mei);
    }

    [Theory]
    [InlineData("MelodyAndBass", "Both", 2)]
    [InlineData("MelodyAndBass", "Tab", 1)]
    [InlineData("Melody", "Notes", 1)]
    public void The_fingers_are_written_once_by_each_fretted_note_on_each_staff_with_ids_of_their_own(string level, string display, int staves)
    {
        (GuitarVersion version, _, string mei) = Fingered(level, display);

        string[] ids = [.. Ids().Matches(mei).Select(match => match.Groups[1].Value)];
        (string Note, string Staff, string Place, string Finger)[] fings = Fingers(mei);
        Assert.Empty(ids.GroupBy(id => id).Where(group => group.Count() > 1).Select(group => group.Key));
        Assert.Equal(mei.Split("<fing ").Length - 1, fings.Length);
        // On the staff every note's, an open string's 0 too (the spec); in the tablature only a fretted note's.
        int tabs = display == "Notes" ? 0 : 1;
        Assert.Equal((version.Notes.Count * (staves - tabs)) + (version.Notes.Count(note => note.Position.Fret > 0) * tabs), fings.Length);
        Assert.DoesNotContain(fings, fing => fing.Note.StartsWith(FrettedNotation.TabIdPrefix, StringComparison.Ordinal) && fing.Finger == "0");
        Assert.All(fings, fing => Assert.Contains(fing.Note, ids));
        Assert.DoesNotContain("<fing", version.Notation(FurElise.Meter, [], FurElise.End, Enum.Parse<GuitarDisplay>(display)).Mei, StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("MelodyAndBass", "Both", 2)]
    [InlineData("MelodyAndBass", "Tab", 1)]
    public void Each_finger_written_is_its_notes_the_apps_over_the_melody_and_under_the_bass(string level, string display, int staves)
    {
        (GuitarVersion version, GuitarFingering fingering, string mei) = Fingered(level, display);

        Assert.All(Fingers(mei), fing =>
        {
            bool tab = fing.Note.StartsWith(FrettedNotation.TabIdPrefix, StringComparison.Ordinal);
            FrettedNote note = version.Notes.Single(each => each.Note.Id == (tab ? fing.Note[FrettedNotation.TabIdPrefix.Length..] : fing.Note));
            Assert.Equal(($"{fingering.Fingers[note.Note.Id]}", note.Line.Voice == GuitarVoice.Bass ? "below" : "above", tab ? $"{staves}" : "1"), (fing.Finger, fing.Place, fing.Staff));
        });
    }

    [Fact]
    public void Guitar_view_answers_each_notes_finger_and_writes_the_fingers_only_when_asked()
    {
        var facade = new MusicCoreFacade();
        facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language":"en"}""");

        JsonElement plain = FacadeCalls.Call(facade, "guitar.view", """{"bars":{"first":1,"last":2}}""");
        JsonElement fingered = FacadeCalls.Call(facade, "guitar.view", """{"bars":{"first":1,"last":2},"fingers":true}""");

        // E4 open on the 1st string, D♯4 on the 4th fret of the 2nd: none and the fourth finger.
        Assert.Equal([0, 4], plain.GetProperty("notes").EnumerateArray().Take(2).Select(note => note.GetProperty("finger").GetInt32()));
        Assert.Equal(plain.GetProperty("notes").ToString(), fingered.GetProperty("notes").ToString());
        Assert.DoesNotContain("<fing", plain.GetProperty("mei").GetString(), StringComparison.Ordinal);
        Assert.Contains("<fing xml:id=\"fing-n_0004\" startid=\"#n_0004\" staff=\"1\" place=\"above\" type=\"suggested\">4</fing>", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
        Assert.Contains("startid=\"#tab-n_0004\"", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
        // The open E: «0» on the staff, nothing more in the tablature, whose 0 is its fret.
        Assert.Contains("<fing xml:id=\"fing-n_0003\" startid=\"#n_0003\" staff=\"1\" place=\"above\" type=\"suggested\">0</fing>", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
        Assert.DoesNotContain("startid=\"#tab-n_0003\"", fingered.GetProperty("mei").GetString(), StringComparison.Ordinal);
        Assert.DoesNotContain(plain.GetProperty("facts").EnumerateArray(), fact => fact.GetProperty("id").GetString() == "guitar.positions");
        Assert.Contains(fingered.GetProperty("facts").EnumerateArray(), fact => fact.GetProperty("id").GetString() == "guitar.positions");
        Assert.Equal("badRequest", FacadeCalls.Error(facade, "guitar.view", """{"fingers":"yes"}"""));
    }

    [Fact]
    public void Bars_of_guitar_view_answer_the_fingers_of_the_whole_piece()
    {
        var facade = new MusicCoreFacade();
        facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language":"en"}""");
        Dictionary<string, int> whole = FacadeCalls.Call(facade, "guitar.view", """{"level":"melodyAndBass"}""").GetProperty("notes").EnumerateArray()
            .ToDictionary(static note => note.GetProperty("id").GetString()!, static note => note.GetProperty("finger").GetInt32());

        JsonElement bars = FacadeCalls.Call(facade, "guitar.view", """{"level":"melodyAndBass","bars":{"first":3,"last":4}}""").GetProperty("notes");

        Assert.NotEqual(0, bars.GetArrayLength());
        Assert.All(bars.EnumerateArray(), note => Assert.Equal(whole[note.GetProperty("id").GetString()!], note.GetProperty("finger").GetInt32()));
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