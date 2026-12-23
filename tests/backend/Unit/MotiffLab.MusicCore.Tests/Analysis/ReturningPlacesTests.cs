using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>What comes back in a piece without a phrase of the musician's: a place's melody elsewhere, exactly, moved or changed.</summary>
public class ReturningPlacesTests
{
    [Fact]
    public void Fur_elises_theme_comes_back_whole_three_times_and_twice_with_another_ending()
    {
        StructureAnalysis theme = Read(1, 8);

        Assert.Equal(
            [(16, 23, 0), (40, 47, 0), (54, 61, 1), (84, 91, 0), (98, 105, 1)],
            theme.Recurrences.Select(static place => (place.FirstBar, place.LastBar, Math.Sign(place.Changes))));
        Assert.All(theme.Recurrences, static place => Assert.Equal(0, place.Transposition));
        MotifFact fact = theme.Facts[0];
        Assert.Equal("The motif is heard 5 more times: 3 at the same pitch and 2 changed.", fact.Brief);
        Assert.Equal("in bars 54–61 at the same pitch, changed", fact.Places[2].Label);
    }

    [Fact]
    public void Fur_elises_bright_middle_is_heard_nowhere_else()
    {
        StructureAnalysis middle = Read(24, 39);

        Assert.Empty(middle.Recurrences);
        Assert.Equal("The motif is not heard anywhere else, at the same pitch or another.", middle.Facts[0].Text);
    }

    [Fact]
    public void A_place_that_starts_inside_a_bar_comes_back_to_the_tick()
    {
        // The theme with its upbeat, from the third eighth of bar 0 to the same place of bar 4.
        StructureAnalysis upbeat = Read(new TickSpan(Tick.Zero, 2640));

        // Bar 4 answers it with another ending; the exact returns start with the last eighth of bars 15, 39, 53 and 97.
        Assert.Equal([new Tick(10560), new Tick(27840), new Tick(37920), new Tick(69600)], upbeat.Recurrences.Where(static place => place.IsExact).Select(static place => place.Span.Onset));
        Assert.All(upbeat.Recurrences.Where(static place => place.IsExact), static place => Assert.Equal(2640, place.Span.Duration));
    }

    [Fact]
    public void A_motif_of_eight_notes_is_heard_changed_where_three_quarters_of_it_stay()
    {
        int[] motif = [60, 62, 64, 65, 67, 65, 64, 62];
        int[] two = [65, 67, 69, 70, 72, 68, 69, 65];
        int[] three = [60, 62, 64, 65, 67, 66, 63, 61];

        Recurrence changed = Assert.Single(Of([.. motif, .. two, .. three]));

        Assert.Equal((new Tick(8 * 480), 5, 2), (changed.Span.Onset, changed.Transposition, changed.Changes));
        Assert.False(changed.IsExact);
        // Seven notes are too few to be heard in a place that changes any of them.
        Assert.Empty(Of([.. motif.Take(7), 60, .. motif.Take(6), 61], 7));

        static IReadOnlyList<Recurrence> Of(int[] pitches, int length = 8)
        {
            Note[] notes = [.. pitches.Select(static (pitch, i) => new Note
            {
                Id = $"n{i}",
                Pitch = new Pitch(pitch),
                Span = new TickSpan(new Tick(i * 480), 480),
                Velocity = 80,
                Track = 0,
                Attribution = Attribution.Imported,
            })];
            MotifSelection selection = MotifSelector.Select(notes, MeterMap.Default, new TickSpan(Tick.Zero, length * 480), SelectionFilter.All);
            return StructureAnalyzer.Analyze(notes, MeterMap.Default, selection, []).Recurrences;
        }
    }

    [Fact]
    public void The_pieces_openings_that_come_back_are_found_with_no_phrase_and_said_without_a_form_letter()
    {
        ImportedPiece piece = FurElise();
        PieceDna dna = PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, null, null);

        Assert.Equal(Tick.Zero, dna.Ideas[0].Span.Onset);
        Assert.Equal([0, 4, 15, 19, 39, 43, 53, 57, 87, 97, 101], dna.Ideas[0].Occurrences.Select(static place => place.FirstBar));
        Assert.All(dna.Ideas, static idea => Assert.DoesNotContain("Opens", idea.Summary, StringComparison.Ordinal));
    }

    /// <summary>The table of the documents of 23 December: a third later in the bar names 9, 11 and 23, and 8, 13, 14 and 15 stay unsure.</summary>
    [Fact]
    public void Fur_elises_chords_are_named_where_the_bar_tells_major_from_minor()
    {
        ImportedPiece piece = FurElise();
        IReadOnlyList<DnaChord> lane = PieceDna.HarmonyOf(piece.Notes, piece.Meter, piece.Keys, piece.End).Harmony;

        string[] said = [.. Enumerable.Range(1, 23).Select(bar => lane.FirstOrDefault(chord => chord.Bar == bar) is not { } chord ? "-" : chord.Clear ? chord.Symbol : "?")];

        Assert.Equal("- Am E Am - Am E ? Am C G Am ? ? ? - Am E Am - Am E Am", string.Join(' ', said));
    }

    [Fact]
    public void Heard_nowhere_else_is_unsure_while_any_note_of_the_piece_is_still_to_check()
    {
        ImportedPiece piece = FurElise();
        Note[] recognised = [.. piece.Notes.Select(static note => note with { Attribution = Attribution.Detected(0.8) })];
        MotifSelection middle = Bars(piece, 24, 39);

        // Bars 5 and 6 are not in the selection, but the place could be heard there.
        MotifFact fact = NoteDoubt.Of(recognised, piece.Meter, [5, 6]).On(StructureAnalyzer.Analyze(recognised, piece.Meter, middle, []), middle)
            .Facts.Single(static fact => fact.Id == "structure.recurrences");

        Assert.Equal("The motif is not heard anywhere else, at the same pitch or another.", fact.Text);
        Assert.Equal((FactCertainty.Uncertain, "Rests on recognised notes still to check in bars 5 and 6."), (fact.Certainty, fact.Doubt));
    }

    [Fact]
    public void The_selections_idea_counts_the_changed_returns_apart_from_the_transposed()
    {
        ImportedPiece piece = FurElise();
        MotifSelection theme = Bars(piece, 1, 8);

        Assert.Equal("Heard again 5 times: 3 exact and 2 changed.", Summary(Words.English));
        Assert.Equal("Звучит ещё 5 раз: 3 точно и 2 с изменениями.", Summary(Words.Russian));

        string Summary(Words words) => PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, theme, StructureAnalyzer.Analyze(piece.Notes, piece.Meter, theme, [], words), words).Ideas[0].Summary;
    }

    private static StructureAnalysis Read(int firstBar, int lastBar)
    {
        MeterMap meter = FurElise().Meter;
        return Read(TickSpan.FromBounds(meter.GetBar(firstBar).Span.Onset, meter.GetBar(lastBar).Span.End));
    }

    private static StructureAnalysis Read(TickSpan place)
    {
        ImportedPiece piece = FurElise();
        MotifSelection selection = MotifSelector.Select(piece.Notes, piece.Meter, place, SelectionFilter.All, MotifSelection.MaxStructureBars);
        return StructureAnalyzer.Analyze(piece.Notes, piece.Meter, selection, []);
    }

    private static MotifSelection Bars(ImportedPiece piece, int first, int last) =>
        MotifSelector.Select(piece.Notes, piece.Meter, TickSpan.FromBounds(piece.Meter.GetBar(first).Span.Onset, piece.Meter.GetBar(last).Span.End), SelectionFilter.All, MotifSelection.MaxStructureBars);

    private static ImportedPiece FurElise()
    {
        string file = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        return PieceImporter.Import(Path.GetFileName(file), File.ReadAllBytes(file)).Piece!;
    }
}