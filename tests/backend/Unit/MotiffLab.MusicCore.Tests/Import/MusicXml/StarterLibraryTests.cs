using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Import.MusicXml;

/// <summary>
/// «Начать с классики» (v1.17, #62): every piece the starter library's manifest lists imports cleanly as one piano part
/// on two staves, with its bars, every hand imported and no note rounded, assumed or repaired; its source and licence are
/// recorded, and only an open licence ships (docs/01-mvp-stage-1.md «Content sources and rights»).
/// </summary>
public class StarterLibraryTests
{
    private static readonly string s_folder = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Starter");

    private static readonly JsonArray s_pieces = JsonNode.Parse(File.ReadAllText(Path.Combine(s_folder, "StarterLibrary.json")))!["pieces"]!.AsArray();

    public static TheoryData<string> Files()
    {
        var files = new TheoryData<string>();
        foreach (JsonNode? piece in s_pieces)
        {
            files.Add(piece!["file"]!.GetValue<string>());
        }

        return files;
    }

    private static JsonNode Entry(string file) => s_pieces.Single(piece => piece!["file"]!.GetValue<string>() == file)!;

    [Fact]
    public void Five_pieces_Fur_Elise_first_each_with_both_languages_and_an_open_licence()
    {
        Assert.Equal(5, s_pieces.Count);
        Assert.Equal("FurElise.musicxml", s_pieces[0]!["file"]!.GetValue<string>());
        Assert.Equal(s_pieces.Count, s_pieces.Select(piece => piece!["id"]!.GetValue<string>()).Distinct().Count());
        Assert.All(s_pieces, piece =>
        {
            foreach (string field in new[] { "title", "composer" })
            {
                Assert.False(string.IsNullOrWhiteSpace(piece![field]!["ru"]!.GetValue<string>()));
                Assert.False(string.IsNullOrWhiteSpace(piece[field]!["en"]!.GetValue<string>()));
            }

            Assert.Contains(piece!["level"]!.GetValue<string>(), new[] { "beginner", "intermediate" });
            Assert.Contains(piece["period"]!.GetValue<string>(), new[] { "baroque", "classical", "romantic" });
            JsonNode source = piece["source"]!;
            Assert.Contains(source["licence"]!.GetValue<string>(), new[] { "Public Domain", "CC0 1.0", "CC BY 4.0", "CC BY 3.0" });
            Assert.StartsWith("https://", source["url"]!.GetValue<string>(), StringComparison.Ordinal);
            Assert.StartsWith("https://", source["licenceUrl"]!.GetValue<string>(), StringComparison.Ordinal);
            foreach (string field in new[] { "edition", "typesetBy", "encodedBy", "checkedAgainst" })
            {
                Assert.False(string.IsNullOrWhiteSpace(source[field]!.GetValue<string>()), field);
            }
        });
    }

    [Theory]
    [MemberData(nameof(Files))]
    public void Each_piece_imports_cleanly_on_two_staves_with_its_bars(string file)
    {
        PieceImportResult result = PieceImporter.Import(file, File.ReadAllBytes(Path.Combine(s_folder, file)));

        ImportedPiece piece = Assert.IsType<ImportedPiece>(result.Piece);
        MusicXmlPartInfo part = Assert.Single(piece.MusicXml!.Parts);
        Assert.Equal(2, part.Staves);
        Assert.True(part.HasHands);
        Assert.NotEmpty(piece.Notes);
        Assert.All(piece.Notes, note => Assert.Equal(Attribution.Imported, note.Hand!.Attribution));
        Assert.Contains(piece.Notes, note => note.Hand!.Value == Hand.Right);
        Assert.Contains(piece.Notes, note => note.Hand!.Value == Hand.Left);
        // Only what every edition without dynamics has (the loudness assumed) and its grace notes, which sound as no note
        // of their own; Für Elise also has its short first-ending bar, as its edition writes it. No note is rounded,
        // assumed, repaired or dropped.
        string[] allowed = file == "FurElise.musicxml"
            ? [MusicXmlIssueCodes.VelocityDefault, MusicXmlIssueCodes.GraceNotesFlagged, MusicXmlIssueCodes.MeasureShort]
            : [MusicXmlIssueCodes.VelocityDefault, MusicXmlIssueCodes.GraceNotesFlagged];
        Assert.All(piece.Report.Issues, issue => Assert.Contains(issue.Code, allowed));
        int bars = piece.MusicXml.Measures.Count(measure => !measure.IsImplicit);
        Assert.Equal(Entry(file)["bars"]!.GetValue<int>(), bars);
    }

    [Theory]
    [MemberData(nameof(Files))]
    public void Each_piece_opens_and_is_written_as_notation(string file)
    {
        var facade = new MusicCoreFacade();
        JsonNode opened = JsonNode.Parse(facade.Open(file, File.ReadAllBytes(Path.Combine(s_folder, file)), """{"language":"ru"}"""))!;
        int piece = opened["piece"]!.GetValue<int>();

        using JsonDocument notation = JsonDocument.Parse(facade.Call(piece, "notation", "{}"));

        Assert.False(notation.RootElement.TryGetProperty("error", out _));
        Assert.Contains("<staff ", notation.RootElement.GetProperty("mei").GetString(), StringComparison.Ordinal);
    }
}