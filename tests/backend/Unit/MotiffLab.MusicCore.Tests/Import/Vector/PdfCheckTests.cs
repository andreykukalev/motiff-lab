using System.Security.Cryptography;
using System.Text;

using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>The verdict on a whole PDF from the readings of its pages (milestone 01, #1428).</summary>
public class PdfCheckTests
{
    /// <summary>Pages by a letter each: r read, i a picture, f an unknown font, l a layout not told apart, u too much in doubt, "." no music.</summary>
    private static PdfCheck Of(string pages) => PdfCheck.Of([.. pages.Select(static (page, index) => new VectorPageReading(
        index + 1, page switch { 'r' => VectorPageKind.Read, '.' => VectorPageKind.Blank, _ => VectorPageKind.Scan }, null, 0, 0, [])
    {
        Reason = page switch { 'i' => VectorPageReason.Image, 'f' => VectorPageReason.Font, 'l' => VectorPageReason.Layout, 'u' => VectorPageReason.Unsure, _ => null },
    })]);

    [Theory]
    [InlineData("rrr", "Whole")]
    [InlineData(".rr", "Whole")]
    [InlineData("riu", "Part")]
    [InlineData(".ri", "Part")]
    [InlineData("iii", "Scan")]
    [InlineData(".i", "Scan")]
    [InlineData("iif", "Unreadable")]
    [InlineData("l", "Unreadable")]
    [InlineData(".u", "Unreadable")]
    [InlineData("..", "Text")]
    [InlineData("..i......", "Text")]
    public void The_pages_say_together_what_the_ipad_reads(string pages, string kind) => Assert.Equal(kind, Of(pages).Kind.ToString());

    [Fact]
    public void The_pages_not_read_are_told_with_their_reasons_and_a_page_without_music_is_not()
    {
        PdfCheck check = Of(".riu");

        Assert.Equal([2], check.Read);
        Assert.Equal([(3, VectorPageReason.Image), (4, VectorPageReason.Unsure)], check.Unread);
    }

    /// <summary>
    /// The app keeps a check for as long as <see cref="VectorReader.Version"/> is the same. When this test is red, the same
    /// PDFs are read differently than before: raise the version, then write the new print here with it.
    /// </summary>
    [Fact]
    public void The_reader_has_a_new_version_when_it_reads_the_same_pages_differently()
    {
        var readings = new StringBuilder();
        foreach (string file in new[] { "fur-elise-a4.pdf", "fur-elise-doubts-a4.pdf", "polonaise-a4.pdf", "prelude-tempo-a4.pdf", "promenade-a4.pdf" })
        {
            foreach (VectorPageReading page in VectorReader.Read(File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Vector", "Fixtures", file))))
            {
                string music = page.MusicXml is { } xml ? Encoding.UTF8.GetString(xml).ReplaceLineEndings("\n") : "";
                readings.Append(string.Create(System.Globalization.CultureInfo.InvariantCulture, $"{file} {page.Number} {page.Kind} {page.Reason} {string.Join(',', page.Doubtful)}\n{music}\n"));
            }
        }

        string print = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(readings.ToString())))[..16];

        Assert.Equal(("6", "36E1BA15F6EB7B0B"), (VectorReader.Version, print));
    }
}