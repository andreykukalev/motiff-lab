using System.Text;

using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Import.MusicXml;

/// <summary>A duration no music has is refused with where it stands, never an error inside the app (#1204).</summary>
public class LongDurationTests
{
    /// <summary>Two measures of 4/4, the second with one <paramref name="element"/> lasting <paramref name="duration"/>.</summary>
    private static MusicXmlImport Import(string element, string duration, int divisions = 1)
    {
        string pitch = "<pitch><step>C</step><octave>4</octave></pitch>";
        return MusicXmlImporter.Import(Encoding.UTF8.GetBytes(
            $"""
            <score-partwise><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">
            <measure number="1"><attributes><divisions>{divisions}</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>
            <note>{pitch}<duration>{4 * divisions}</duration></note></measure>
            <measure number="2"><{element}>{(element == "note" ? pitch : "")}<duration>{duration}</duration></{element}></measure>
            </part></score-partwise>
            """));
    }

    [Theory]
    [InlineData("note", "999999999999")]
    [InlineData("note", "9223372036854775807")]
    [InlineData("note", "99999999999999999999999")]
    [InlineData("forward", "999999999999")]
    [InlineData("backup", "999999999999")]
    public void A_duration_longer_than_any_music_is_damaged_and_says_where(string element, string duration)
    {
        var error = Assert.Throws<MusicXmlImportException>(() => Import(element, duration));

        Assert.Equal(MusicXmlImportFailure.Damaged, error.Failure);
        Assert.Equal("This MusicXML file is damaged: a duration in measure 2 of Piano lasts longer than any music does, so the notes after it cannot be placed.", error.Message);
    }

    [Fact]
    public void A_big_number_in_fine_divisions_is_an_ordinary_duration()
    {
        // 4 quarters of 1,000,000 divisions each.
        Assert.Equal(2, Import("note", "4000000", divisions: 1_000_000).Notes.Count);
    }
}