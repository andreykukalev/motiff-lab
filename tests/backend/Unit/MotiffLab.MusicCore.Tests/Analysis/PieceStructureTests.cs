using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// One source of structure (#347; decision record 0027, section 5): the phrases, the Contents and Piece DNA read the
/// same <see cref="PieceStructure"/>, so the sections of the form, their letters and their bars are the same wherever
/// they are shown. The phrases are the musician's own (decision record 0043): each test sets them.
/// </summary>
public class PieceStructureTests
{
    /// <summary>Four bars of 4/4, or more of a shorter bar: the stretch the tests of the facade mark as a phrase.</summary>
    private const long FourBars = 4 * 4 * CanonicalTime.TicksPerQuarter;

    /// <summary>Für Elise and the two golden projects of version 12.</summary>
    public static TheoryData<string> Pieces => new()
    {
        Path.Combine("Import", "MusicXml", "Fixtures", "FurElise.musicxml"),
        Path.Combine("Golden", "v12-paterlini-all-my-joy.motiff.json"),
        Path.Combine("Golden", "v12-einaudi-santiago.motiff.json"),
    };

    [Theory]
    [MemberData(nameof(Pieces))]
    public void The_contents_and_piece_dna_show_the_same_sections_letters_and_bars(string path)
    {
        var facade = new MusicCoreFacade();
        JsonElement opened = Parse(facade.Open(Path.GetFileName(path), File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, path)), """{"language":"en","id":"p_structure"}"""));
        Assert.False(opened.TryGetProperty("error", out _), opened.GetRawText());
        int piece = opened.GetProperty("piece").GetInt32();
        Assert.Empty(Sections(Parse(facade.Call(piece, "dna", null))));
        Assert.True(Tests.Facade.FacadePhrases.MarkEvery(facade, piece, FourBars) > 1);

        // The map's form lane, the sections the iPad Contents lists.
        (string Label, double Onset, double End, int FirstBar, int LastBar)[] form = Sections(Parse(facade.Call(piece, "dna", null)));
        Assert.NotEmpty(form);

        // A selection asks the map for its own ideas but leaves the form of the piece as it is.
        Parse(facade.Call(piece, "select", $$$"""{"span":{"onset":{{{form[0].Onset}}},"end":{{{form[0].End}}}}}"""));
        Assert.Equal(form, Sections(Parse(facade.Call(piece, "dna", null))));

        // Add Structure bookmarks, from the Contents or from the map: one per section, its letter and its bars.
        JsonElement[] filed = [.. Parse(facade.Call(piece, "bookmark.form", """{"now":"2026-11-11T10:00:00Z"}""")).GetProperty("bookmarks").EnumerateArray()
            .Where(bookmark => bookmark.GetProperty("category").GetString() == "structure")];
        Assert.Equal(
            form.Select(section => ($"Section {section.Label}, {(section.FirstBar == section.LastBar ? $"bar {section.FirstBar}" : $"bars {section.FirstBar}–{section.LastBar}")}", section.Onset, section.End)),
            filed.Select(bookmark => (bookmark.GetProperty("title").GetString()!, bookmark.GetProperty("span").GetProperty("onset").GetDouble(), bookmark.GetProperty("span").GetProperty("end").GetDouble())));
        facade.Close(piece);
    }

    [Theory]
    [MemberData(nameof(Pieces))]
    public void A_tap_on_a_section_chip_selects_it_or_its_first_bars_a_selection_holds(string path)
    {
        var facade = new MusicCoreFacade();
        int piece = Parse(facade.Open(Path.GetFileName(path), File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, path)), """{"language":"en","id":"p_structure"}""")).GetProperty("piece").GetInt32();
        Tests.Facade.FacadePhrases.MarkEvery(facade, piece, FourBars);
        Assert.NotEmpty(Parse(facade.Call(piece, "dna", null)).GetProperty("form").GetProperty("sections").EnumerateArray());

        foreach (JsonElement section in Parse(facade.Call(piece, "dna", null)).GetProperty("form").GetProperty("sections").EnumerateArray())
        {
            JsonElement passage = section.GetProperty("passage");
            JsonElement selectable = section.GetProperty("selectable");
            double onset = selectable.GetProperty("onset").GetDouble();
            double end = selectable.GetProperty("end").GetDouble();
            Assert.Equal(passage.GetProperty("onset").GetDouble(), onset);
            Assert.True(end <= passage.GetProperty("end").GetDouble());

            // The span the iPad Contents sends is one a selection holds: the select call takes it.
            JsonElement selected = Parse(facade.Call(piece, "select", $$$"""{"span":{"onset":{{{onset}}},"end":{{{end}}}}}"""));
            Assert.False(selected.TryGetProperty("error", out _), $"{section.GetProperty("label").GetString()}: {selected.GetRawText()}");
            int bars = passage.GetProperty("lastBar").GetInt32() - passage.GetProperty("firstBar").GetInt32() + 1;
            Assert.Equal(bars <= MusicCore.Motifs.MotifSelection.MaxStructureBars, end == passage.GetProperty("end").GetDouble());
        }

        facade.Close(piece);
    }

    /// <summary>
    /// Für Elise is the rondo A B A C A the ear hears (#365), in the bar and sixteenth of the file where each section starts:
    /// the refrain a a b a with its repeats; the F major episode and the E–D♯ link; the refrain again from its upbeat in bar
    /// 39, without repeats; the episode over the A pedal with the arpeggios and the chromatic run; the last refrain from its
    /// first full bar. A return inside a refrain (the a after b, at 15.4, 53.4 and 97.4) stays in it. The refrain comes back
    /// unchanged each time, so it keeps its letter without a prime: what it leaves out are the repeat and its endings, and
    /// it closes in bar 105 on the A that opens the endings, without their lead-in.
    /// </summary>
    [Fact]
    public void The_form_of_fur_elise_is_the_rondo_a_b_a_c_a()
    {
        ImportedPiece piece = FurElise();

        IReadOnlyList<DnaSection> form = Structure(piece).Sections;

        Assert.Equal(
            [("A", 0, 23, (0, 0)), ("B", 24, 39, (24, 0)), ("A", 39, 60, (39, 4)), ("C", 61, 83, (61, 0)), ("A", 84, 105, (84, 0))],
            form.Select(section => (section.Label, section.FirstBar, section.LastBar, Start(piece, section.Span.Onset))));
        Assert.Equal(piece.End, form[^1].Span.End);
        Assert.Equal(["section_3", "section_5"], form[0].SharesWith);
        Assert.Empty(form[1].SharesWith);
    }

    [Fact]
    public void A_long_section_selects_its_first_thirty_two_bars()
    {
        ImportedPiece piece = FurElise();
        var whole = new DnaSection("section_1", "A", TickSpan.FromBounds(Tick.Zero, piece.End), 0, 105, []);

        Assert.Equal(TickSpan.FromBounds(Tick.Zero, piece.Meter.GetBar(31).Span.End), FormAnalyzer.Selectable(whole, piece.Meter));
        DnaSection refrain = Structure(piece).Sections[0];
        Assert.Equal(refrain.Span, FormAnalyzer.Selectable(refrain, piece.Meter));
    }

    [Fact]
    public void Piece_dna_shows_the_sections_the_structure_holds()
    {
        ImportedPiece piece = FurElise();
        PieceStructure structure = Structure(piece);

        PieceDna dna = PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, selection: null, structure: null, default, structure);

        // The web Contents lists structure.Sections; the map shows the same list, not one of its own.
        Assert.Same(structure.Sections, dna.Form);
        Assert.Same(structure.Motifs, structure.Motifs);
        Assert.Same(structure, structure.With(Phrased.Own([.. Phrased.FurElise.Ends.Select(end => end.Value)])));
        Assert.NotSame(structure, structure.With(Phrased.Own(2880)));
    }

    [Fact]
    public void Piece_dna_writes_the_ideas_in_the_language_chosen_after_the_structure_was_read()
    {
        ImportedPiece piece = FurElise();
        PieceStructure english = Structure(piece);

        // The web app keeps the structure across a change of the interface language; the map is built in the new one.
        PieceDna dna = PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, selection: null, structure: null, Words.For("ru"), english);

        Assert.NotEmpty(dna.Ideas);
        Assert.All(dna.Ideas, idea => Assert.StartsWith("Идея", idea.Title, StringComparison.Ordinal));
        Assert.Equal(english.Motifs.Select(idea => idea.Span), dna.Ideas.Select(idea => idea.Span));
    }

    [Fact]
    public void Every_phrase_of_fur_elise_says_how_it_ends()
    {
        // Phrase 14 ends on a note outside the scale over E in the bass: a half close with no degree to name.
        PieceStructure structure = Structure(FurElise());

        Assert.Equal(21, structure.Phrases.Count);
        Assert.All(structure.Phrases, phrase =>
        {
            MotifFact fact = structure.Closes.Fact(phrase);
            Assert.Equal($"phrase.close.{phrase.Number}", fact.Id);
            Assert.NotEmpty(fact.Text);
            Assert.NotEqual(FactCertainty.Detected, fact.Certainty);
        });
        Assert.Equal(
            "Half Full None Half None Half None None Half Half None Half Half Half Full None Half Half None Half Full",
            string.Join(' ', structure.Closes.Closes.Select(close => close.Kind)));
        Assert.Equal("Phrase 14 ends on G♯2, outside the scale, over the dominant in the bass: a half close.", structure.Closes.Fact(structure.Phrases[13]).Text);
    }

    /// <summary>Rule 4 of the brief's 7.1 (decision record 0043): with no phrases of the musician's nothing is read in their place, and phrases past the piece's end are not its phrases.</summary>
    [Fact]
    public void Without_the_musicians_phrases_the_structure_has_no_phrases_closes_sections_or_motifs()
    {
        ImportedPiece piece = FurElise();
        PieceStructure none = PieceStructure.Of(piece.Notes, piece.Meter, OwnPhrases.None, piece.End);
        PieceStructure past = PieceStructure.Of(piece.Notes, piece.Meter, Phrased.Own(2880, piece.End.Value + 1), piece.End);

        Assert.Empty(none.Phrases);
        Assert.Empty(none.Closes.Closes);
        Assert.Empty(none.Sections);
        Assert.Empty(none.Motifs);
        Assert.Empty(PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, selection: null, structure: null, default, none).Cadences);
        Assert.Equal([1], past.Phrases.Select(phrase => phrase.Number));
    }

    [Fact]
    public void The_structure_is_the_same_every_time_it_is_read()
    {
        ImportedPiece piece = FurElise();
        PieceStructure first = Structure(piece);
        PieceStructure second = Structure(piece);

        Assert.Equal(first.Phrases, second.Phrases);
        Assert.Equal(first.Sections, second.Sections, SectionComparer.Instance);
        Assert.Equal(first.Motifs.Select(idea => idea.Span), second.Motifs.Select(idea => idea.Span));
    }

    private static ImportedPiece FurElise()
    {
        string file = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        return PieceImporter.Import(Path.GetFileName(file), File.ReadAllBytes(file)).Piece!;
    }

    private static (int Bar, int Sixteenth) Start(ImportedPiece piece, Tick at)
    {
        Bar bar = piece.Meter.BarAt(at);
        return (bar.Number, (int)((at.Value - bar.Span.Onset.Value) / (CanonicalTime.TicksPerQuarter / 4)));
    }

    private static PieceStructure Structure(ImportedPiece piece) => Phrased.Structure(piece);

    private static JsonElement Parse(string answer) => JsonDocument.Parse(answer).RootElement.Clone();

    private static (string Label, double Onset, double End, int FirstBar, int LastBar)[] Sections(JsonElement dna) =>
        [.. dna.GetProperty("form").GetProperty("sections").EnumerateArray().Select(section =>
        {
            JsonElement passage = section.GetProperty("passage");
            return (section.GetProperty("label").GetString()!, passage.GetProperty("onset").GetDouble(), passage.GetProperty("end").GetDouble(), passage.GetProperty("firstBar").GetInt32(), passage.GetProperty("lastBar").GetInt32());
        })];

    private sealed class SectionComparer : IEqualityComparer<DnaSection>
    {
        public static readonly SectionComparer Instance = new();

        public bool Equals(DnaSection? x, DnaSection? y) =>
            x is not null && y is not null && x.Id == y.Id && x.Label == y.Label && x.Span == y.Span && x.SharesWith.SequenceEqual(y.SharesWith);

        public int GetHashCode(DnaSection obj) => HashCode.Combine(obj.Id, obj.Label, obj.Span);
    }
}