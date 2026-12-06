using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>Recurrences, phrase spans and new material (S1-A4).</summary>
public class StructureAnalyzerTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    private static readonly MeterMap s_meter = MeterMap.Default;

    private static Note Note(string id, int pitch, long onset, long duration, int track = 0) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = track,
        Attribution = Attribution.Imported,
    };

    /// <summary>Quarter notes in 4/4, one array per bar; a 0 pitch is a rest.</summary>
    private static Note[] Piece(params int[][] bars) =>
        [.. bars.SelectMany((pitches, bar) => pitches
            .Select((pitch, beat) => (pitch, beat))
            .Where(entry => entry.pitch > 0)
            .Select(entry => Note($"b{bar + 1}.{entry.beat + 1}", entry.pitch, (bar * Bar) + (entry.beat * Quarter), Quarter)))];

    /// <summary>C D E C | C D E C | E F G G | F G A F | C D E C: bar 2 and 5 repeat bar 1, bar 4 is bar 1 a 4th higher.</summary>
    private static Note[] Song() => Piece([60, 62, 64, 60], [60, 62, 64, 60], [64, 65, 67, 67], [65, 67, 69, 65], [60, 62, 64, 60]);

    private static StructureAnalysis Analyze(Note[] notes, int firstBar, int lastBar, IEnumerable<PhraseBoundary>? phrases = null, SelectionFilter? filter = null) =>
        StructureAnalyzer.Analyze(
            notes,
            s_meter,
            MotifSelector.Select(notes, s_meter, TickSpan.FromBounds(new Tick((firstBar - 1) * Bar), new Tick(lastBar * Bar)), filter ?? SelectionFilter.All),
            phrases ?? []);

    private static MotifFact Fact(StructureAnalysis analysis, string id) => Assert.Single(analysis.Facts, fact => fact.Id == id);

    /// <summary>Each place of a fact as "label: note ids", or the label alone for a stretch of time.</summary>
    private static string[] Places(MotifFact fact) =>
        [.. fact.Places.Select(place => place.NoteIds.Count == 0 ? place.Label : $"{place.Label}: {string.Join(" ", place.NoteIds)}")];

    [Fact]
    public void Exact_and_transposed_recurrences_are_found()
    {
        StructureAnalysis analysis = Analyze(Song(), 1, 1);

        Assert.Equal([(2, 0), (4, 5), (5, 0)], analysis.Recurrences.Select(recurrence => (recurrence.FirstBar, recurrence.Transposition)));
        Assert.Equal(["b4.1", "b4.2", "b4.3", "b4.4"], analysis.Recurrences[1].NoteIds);
        MotifFact fact = Fact(analysis, "structure.recurrences");
        Assert.Equal("The motif is heard 3 more times: 2 at the same pitch, 1 at another. It comes in bar 2 at the same pitch, in bar 4 a perfect 4th higher and in bar 5 at the same pitch.", fact.Text);
        Assert.Equal("The motif is heard 3 more times: 2 at the same pitch, 1 at another.", fact.Brief);
        Assert.Equal(FactCertainty.Detected, fact.Certainty);
        Assert.Equal(FactLens.Structure, fact.Lens);
    }

    [Fact]
    public void Each_recurrence_is_a_place_with_its_notes()
    {
        StructureAnalysis analysis = Analyze(Song(), 1, 1);

        MotifFact fact = Fact(analysis, "structure.recurrences");
        Assert.Equal(
            ["in bar 2 at the same pitch: b2.1 b2.2 b2.3 b2.4", "in bar 4 a perfect 4th higher: b4.1 b4.2 b4.3 b4.4", "in bar 5 at the same pitch: b5.1 b5.2 b5.3 b5.4"],
            Places(fact));
        Assert.Equal(analysis.Recurrences.Select(recurrence => recurrence.Span), fact.Places.Select(place => place.Span));
        Assert.Empty(Fact(Analyze(Song(), 3, 3), "structure.recurrences").Places);
    }

    [Fact]
    public void Phrases_and_new_material_are_places_in_bars()
    {
        PhraseBoundary[] slur = [new(new Tick(2 * Bar), [PhraseEvidence.Slur], Attribution.Imported)];

        StructureAnalysis marked = Analyze(Song(), 4, 4, slur);
        StructureAnalysis unmarked = Analyze(Song(), 1, 1);

        Assert.Equal(
            [("phrase 1, bars 1–2", new TickSpan(Tick.Zero, 2 * Bar)), ("phrase 2, bars 3–5", new TickSpan(new Tick(2 * Bar), 3 * Bar))],
            Fact(marked, "structure.phrases").Places.Select(place => (place.Label, place.Span)));
        Assert.Equal(["bars 1–5"], Places(Fact(unmarked, "structure.phrases")));
        MotifFact newMaterial = Fact(unmarked, "structure.new-material");
        Assert.Equal(["bar 1: b1.1 b1.2 b1.3 b1.4", "bar 3: b3.1 b3.2 b3.3 b3.4"], Places(newMaterial));
        Assert.Equal(new TickSpan(new Tick(2 * Bar), Bar), newMaterial.Places[1].Span);
    }

    /// <summary>
    /// v1.12 plan item 8 (the lead's decision 5): the stream's line says how often the motif is heard elsewhere and at which
    /// pitch in plain words, from the two counts the fact has, never «(точно: 3, с транспозицией: 0)».
    /// </summary>
    [Theory]
    [InlineData(1, "en", "The motif is heard 3 more times: 2 at the same pitch, 1 at another.")]
    [InlineData(1, "ru", "Мотив звучит ещё 3 раза: 2 — на той же высоте, 1 — на другой.")]
    [InlineData(2, "en", "The motif is heard twice more, always at the same pitch.")]
    [InlineData(2, "ru", "Мотив звучит ещё 2 раза, всегда на той же высоте.")]
    [InlineData(3, "en", "The motif is heard once more, at the same pitch.")]
    [InlineData(3, "ru", "Мотив звучит ещё раз, на той же высоте.")]
    [InlineData(4, "en", "The motif is heard 3 more times, always at another pitch.")]
    [InlineData(4, "ru", "Мотив звучит ещё 3 раза, всегда на другой высоте.")]
    public void How_often_and_at_which_pitch_the_motif_is_heard_reads_as_a_sentence(int piece, string language, string brief)
    {
        Note[] notes = piece switch
        {
            1 => Song(),
            // Bar 1 again in bars 2 and 4: twice, at the same pitch.
            2 => Piece([60, 62, 64, 60], [60, 62, 64, 60], [67, 65, 64, 62], [60, 62, 64, 60]),
            // Bar 1 again in bar 3 only.
            3 => Piece([60, 62, 64, 60], [67, 65, 64, 62], [60, 62, 64, 60]),
            // Bar 1 a step, a 4th and a 5th higher: three times, each at another pitch.
            _ => Piece([60, 62, 64, 60], [62, 64, 66, 62], [65, 67, 69, 65], [67, 69, 71, 67]),
        };
        StructureAnalysis analysis = StructureAnalyzer.Analyze(
            notes, s_meter, MotifSelector.Select(notes, s_meter, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), SelectionFilter.All), [], Words.For(language));

        Assert.Equal(brief, Fact(analysis, "structure.recurrences").Brief);
    }

    /// <summary>
    /// v1.12 review: where the motif comes is a whole sentence, its pitch in the words of the count before it; the bars alone
    /// when the count says always at the same pitch.
    /// </summary>
    [Fact]
    public void Where_the_motif_comes_is_a_whole_sentence()
    {
        Note[] twice = Piece([60, 62, 64, 60], [60, 62, 64, 60], [67, 65, 64, 62], [60, 62, 64, 60]);
        Assert.Equal(
            "The motif is heard twice more, always at the same pitch. It comes in bar 2 and in bar 4.",
            Fact(Analyze(twice, 1, 1), "structure.recurrences").Text);
        Assert.Equal(["in bar 2 at the same pitch: b2.1 b2.2 b2.3 b2.4", "in bar 4 at the same pitch: b4.1 b4.2 b4.3 b4.4"], Places(Fact(Analyze(twice, 1, 1), "structure.recurrences")));

        StructureAnalysis analysis = StructureAnalyzer.Analyze(
            Song(), s_meter, MotifSelector.Select(Song(), s_meter, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), SelectionFilter.All), [], Words.Russian);

        Assert.Equal(
            "Мотив звучит ещё 3 раза: 2 — на той же высоте, 1 — на другой. Он звучит в такте 2 на той же высоте, в такте 4 на чистую кварту выше и в такте 5 на той же высоте.",
            Fact(analysis, "structure.recurrences").Text);
    }

    [Fact]
    public void A_motif_heard_earlier_says_where_it_is_first_heard()
    {
        MotifFact fact = Fact(Analyze(Song(), 2, 2), "structure.recurrences");

        Assert.Equal(
            "The motif is heard 3 more times: 2 at the same pitch, 1 at another. It comes in bar 1 at the same pitch, in bar 4 a perfect 4th higher and in bar 5 at the same pitch. It is first heard in bar 1.",
            fact.Text);
    }

    [Fact]
    public void A_motif_heard_once_or_too_short_says_so()
    {
        Note[] song = Song();
        Note[] two = Piece([60, 62, 0, 0], [60, 62, 0, 0]);

        Assert.Equal("The motif is not heard anywhere else, at the same pitch or another.", Fact(Analyze(song, 3, 3), "structure.recurrences").Text);
        StructureAnalysis tooShort = Analyze(two, 1, 1);
        Assert.Empty(tooShort.Recurrences);
        Assert.Equal("With 2 notes in its line, the motif is too short to search for recurrences; it takes 3.", Fact(tooShort, "structure.recurrences").Text);
    }

    [Fact]
    public void Rhythm_must_match_but_lengths_need_not()
    {
        Note[] notes =
        [
            .. Piece([60, 62, 64, 60]),
            Note("short1", 60, Bar, Quarter / 2), Note("short2", 62, Bar + Quarter, Quarter / 2), Note("short3", 64, Bar + (2 * Quarter), Quarter / 2), Note("short4", 60, Bar + (3 * Quarter), Quarter / 2),
            Note("late1", 60, 2 * Bar, Quarter), Note("late2", 62, (2 * Bar) + Quarter, Quarter), Note("late3", 64, (2 * Bar) + (3 * Quarter), Quarter), Note("late4", 60, 3 * Bar, Quarter),
        ];

        StructureAnalysis analysis = Analyze(notes, 1, 1);

        Assert.Equal(["short1", "short2", "short3", "short4"], Assert.Single(analysis.Recurrences).NoteIds);
    }

    [Fact]
    public void Recurrences_do_not_overlap_the_motif_or_each_other()
    {
        Note[] notes = Piece([60, 60, 60, 60], [60, 60, 60, 60], [60, 60, 60, 60]);

        StructureAnalysis analysis = Analyze(notes, 1, 1);

        Assert.Equal([2, 3], analysis.Recurrences.Select(recurrence => recurrence.FirstBar));
    }

    [Fact]
    public void Only_notes_that_pass_the_filter_are_searched()
    {
        Note[] notes = [.. Song(), .. Piece([60, 62, 64, 60]).Select(note => note with { Id = "lh" + note.Id, Track = 1, Span = new TickSpan(note.Span.Onset.Offset(5 * Bar), note.Span.Duration) })];

        StructureAnalysis all = Analyze(notes, 1, 1);
        StructureAnalysis track = Analyze(notes, 1, 1, filter: SelectionFilter.ForTrack(0));

        Assert.Equal(4, all.Recurrences.Count);
        Assert.Equal(3, track.Recurrences.Count);
    }

    [Fact]
    public void New_material_is_every_bar_that_repeats_no_earlier_bar()
    {
        StructureAnalysis analysis = Analyze(Song(), 1, 1);

        Assert.Equal([1, 3], analysis.NewMaterialBars);
        Assert.Equal("New material in bars 1 and 3; the other 3 bars repeat an earlier bar, at the same pitch or another.", Fact(analysis, "structure.new-material").Text);
        Assert.Equal(
            "Every bar with notes brings new material (2 bars); none repeats an earlier bar.",
            Fact(Analyze(Piece([60, 62, 64, 60], [67, 65, 64, 62]), 1, 1), "structure.new-material").Text);
    }

    /// <summary>
    /// v1.12 plan item 8: the stream's line counts the bars that repeat an earlier one, its words agreeing with the count, and
    /// names the others as the bars with notes (an empty bar is neither): bar 1, then it <paramref name="repeated"/> times,
    /// a new bar and an empty one.
    /// </summary>
    [Theory]
    [InlineData(1, "en", "1 bar repeats an earlier one; the other bars with notes bring new material.")]
    [InlineData(1, "ru", "1 такт повторяет более ранний, остальные такты с нотами приносят новый материал.")]
    [InlineData(2, "en", "2 bars repeat earlier ones; the other bars with notes bring new material.")]
    [InlineData(2, "ru", "2 такта повторяют более ранние, остальные такты с нотами приносят новый материал.")]
    [InlineData(5, "en", "5 bars repeat earlier ones; the other bars with notes bring new material.")]
    [InlineData(5, "ru", "5 тактов повторяют более ранние, остальные такты с нотами приносят новый материал.")]
    [InlineData(21, "en", "21 bars repeat earlier ones; the other bars with notes bring new material.")]
    [InlineData(21, "ru", "21 такт повторяет более ранний, остальные такты с нотами приносят новый материал.")]
    public void The_bars_that_repeat_are_counted_in_a_sentence(int repeated, string language, string brief)
    {
        int[] first = [60, 62, 64, 60];
        Note[] notes = Piece([first, .. Enumerable.Repeat(first, repeated), [67, 65, 64, 62], [0, 0, 0, 0]]);
        StructureAnalysis analysis = StructureAnalyzer.Analyze(
            notes, s_meter, MotifSelector.Select(notes, s_meter, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), SelectionFilter.All), [], Words.For(language));

        Assert.Equal(brief, Fact(analysis, "structure.new-material").Brief);
    }

    [Theory]
    [InlineData("en", "1 bar repeats an earlier one; the other bar with notes brings new material.")]
    [InlineData("ru", "1 такт повторяет более ранний, другой такт с нотами приносит новый материал.")]
    public void One_new_bar_is_named_alone(string language, string brief)
    {
        Note[] notes = Piece([60, 62, 64, 60], [60, 62, 64, 60]);
        StructureAnalysis analysis = StructureAnalyzer.Analyze(
            notes, s_meter, MotifSelector.Select(notes, s_meter, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), SelectionFilter.All), [], Words.For(language));

        Assert.Equal(brief, Fact(analysis, "structure.new-material").Brief);
    }

    [Fact]
    public void Phrase_spans_run_between_boundaries_and_name_the_motif_s_phrase()
    {
        PhraseBoundary[] slur = [new(new Tick(2 * Bar), [PhraseEvidence.Slur], Attribution.Imported)];
        PhraseBoundary[] rest = [new(new Tick(2 * Bar), [PhraseEvidence.Rest], Attribution.Inferred(PhraseBoundaryFinder.RestConfidence))];

        StructureAnalysis marked = Analyze(Song(), 4, 4, slur);
        MotifFact fromRest = Fact(Analyze(Song(), 1, 1, rest), "structure.phrases");
        MotifFact none = Fact(Analyze(Song(), 1, 1), "structure.phrases");

        Assert.Equal([(1, 2), (3, 5)], marked.Phrases.Select(phrase => (phrase.FirstBar, phrase.LastBar)));
        MotifFact phrases = Fact(marked, "structure.phrases");
        Assert.Equal("2 phrases: bars 1–2, bars 3–5 (2 and 3 bars). The motif starts in phrase 2.", phrases.Text);
        Assert.Equal(FactCertainty.Detected, phrases.Certainty);
        Assert.Equal(FactCertainty.Inferred, fromRest.Certainty);
        Assert.Equal("No phrase boundary is marked, so the notes read as one span, bars 1–5.", none.Text);
    }

    [Fact]
    public void The_phrases_basis_names_what_each_inferred_boundary_rests_on()
    {
        PhraseBoundary[] rest = [new(new Tick(2 * Bar), [PhraseEvidence.Rest], Attribution.Inferred(PhraseBoundaryFinder.RestConfidence))];
        PhraseBoundary[] returns =
        [
            new(new Tick(Bar), [PhraseEvidence.Repetition], Attribution.Inferred(PhraseBoundaryFinder.RepetitionConfidence)),
            new(new Tick(2 * Bar), [PhraseEvidence.Slur, PhraseEvidence.Rest], Attribution.Imported),
            new(new Tick(4 * Bar), [PhraseEvidence.Restatement], Attribution.Inferred(PhraseBoundaryFinder.RestatementConfidence)),
        ];

        string fromRest = Fact(Analyze(Song(), 1, 1, rest), "structure.phrases").Basis;
        MotifFact fromReturns = Fact(Analyze(Song(), 1, 1, returns), "structure.phrases");
        MotifFact russian = Fact(StructureAnalyzer.Analyze(Song(), s_meter, MotifSelector.Select(Song(), s_meter, new TickSpan(new Tick(0), Bar), SelectionFilter.All), returns, Words.Russian), "structure.phrases");

        Assert.EndsWith(" Some boundaries are a reading of the notes, not a mark in the score: each of them rests only on a rest of a beat or more.", fromRest);
        Assert.EndsWith(
            " Some boundaries are a reading of the notes, not a mark in the score: each of them rests only on a passage that comes back note for note or a passage that starts again at once.",
            fromReturns.Basis);
        Assert.Equal(FactCertainty.Inferred, fromReturns.Certainty);
        Assert.EndsWith(
            " Некоторые границы — прочтение нот, а не знак в нотах: каждая из них стоит только по возврату отрывка нота в ноту или немедленному повтору отрывка.",
            russian.Basis);
    }

    [Fact]
    public void Chords_make_the_line_an_inference()
    {
        Note[] notes = [.. Song(), Note("low", 48, 0, Quarter)];

        StructureAnalysis analysis = Analyze(notes, 1, 1);

        Assert.All(new[] { "structure.recurrences", "structure.new-material" }, id => Assert.Equal(FactCertainty.Inferred, Fact(analysis, id).Certainty));
        Assert.Equal(3, analysis.Recurrences.Count);
    }

    [Fact]
    public void An_empty_selection_has_no_structure_and_analysis_is_deterministic()
    {
        Note[] notes = Song();
        PhraseBoundary[] phrases = [new(new Tick(2 * Bar), [PhraseEvidence.Slur], Attribution.Imported)];

        Assert.Empty(Analyze(notes, 6, 6).Facts);
        StructureAnalysis first = Analyze(notes, 1, 1, phrases);
        StructureAnalysis second = Analyze([.. notes.Reverse()], 1, 1, phrases);
        Assert.Equal(first.Facts, second.Facts);
        Assert.Equal(first.Recurrences.Select(recurrence => recurrence.NoteIds), second.Recurrences.Select(recurrence => recurrence.NoteIds));
    }
}