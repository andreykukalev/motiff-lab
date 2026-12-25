using System.Runtime.CompilerServices;
using System.Text;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Tests.PaperLayout;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>
/// The notation on the lines and pages a piece keeps (decision record 0047): tests/contracts/broken-lines.mei, a break before
/// the bar each line begins with, which tests/shared/broken-lines.test.mjs engraves with the app's Verovio.
/// </summary>
public class BrokenLinesTests
{
    private const string Contract = "broken-lines.mei";

    private static string Written(ScoreLines? lines) => NotationGenerator.FromMusicXml(Piece().MusicXml!, "Für Elise", lines: lines).Mei;

    private static ImportedPiece Piece() => PieceImporter.Import("elise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", "Analysis", "elise.musicxml"))).Piece!;

    [Fact]
    public void The_notation_breaks_where_the_lines_and_pages_kept_begin()
    {
        ImportedPiece piece = Piece();

        string written = Written(ScoreLines.From(piece.Meter, piece.End, [0, 3, 8, 9, 12, .. Enumerable.Range(0, 16).Select(static line => 16 + (5 * line))], [0, 9]));

        if (Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1")
        {
            File.WriteAllText(SourcePath(), written);
            return;
        }

        Assert.Equal(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", Contract)).ReplaceLineEndings("\n"), written.ReplaceLineEndings("\n"));
        Assert.Equal(Written(null), written.Replace("<sb />", "", StringComparison.Ordinal).Replace("<pb />", "", StringComparison.Ordinal));
    }

    /// <summary>A line that begins with an ending breaks before it, never between its bracket and its bar.</summary>
    [Fact]
    public void A_line_that_begins_with_an_ending_breaks_before_its_bracket()
    {
        string score = Encoding.UTF8.GetString(PrintedScore.Xml(4, [3]))
            .Replace("<measure number=\"2\">", "<measure number=\"2\"><barline location=\"left\"><ending number=\"1\" type=\"start\"/></barline>", StringComparison.Ordinal)
            .Replace("</note></measure><measure number=\"3\"><print new-system=\"yes\"/>", "</note><barline location=\"right\"><ending number=\"1\" type=\"stop\"/><repeat direction=\"backward\"/></barline></measure>"
                + "<measure number=\"3\"><print new-system=\"yes\"/><barline location=\"left\"><ending number=\"2\" type=\"start\"/></barline>", StringComparison.Ordinal)
            .Replace("</note></measure><measure number=\"4\">", "</note><barline location=\"right\"><ending number=\"2\" type=\"stop\"/></barline></measure><measure number=\"4\">", StringComparison.Ordinal);
        ImportedPiece piece = PrintedScore.Piece(Encoding.UTF8.GetBytes(score));

        string written = NotationGenerator.FromMusicXml(piece.MusicXml!, "endings", lines: ScoreLines.From(piece.Meter, piece.End, [1, 3], [])).Mei;

        Assert.Contains("</ending><sb /><ending label=\"2.\">", written, StringComparison.Ordinal);
    }

    private static string SourcePath([CallerFilePath] string source = "") => Path.Combine(Path.GetDirectoryName(source)!, "..", "..", "..", "..", "contracts", Contract);
}
