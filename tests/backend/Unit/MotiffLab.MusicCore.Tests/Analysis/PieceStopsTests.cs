using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// Where a piece stops, read from the notes alone (<see cref="PieceStops"/>; behavior.ru.md 6.8, item 10): what a pianist
/// hears as a stop is found, nothing is made up, and the musician's phrases change nothing.
/// </summary>
public class PieceStopsTests
{
    private const long Quarter = CanonicalTime.TicksPerQuarter;
    private const long Bar = 4 * Quarter;

    [Fact]
    public void Fur_elise_stops_without_a_phrase_in_4_on_tension_and_in_8_at_home()
    {
        ImportedPiece piece = Piece("Import/MusicXml/Fixtures/FurElise.musicxml");

        PieceDna dna = Dna(piece, OwnPhrases.None);

        // Bar 4 stops inside the bar: on the E after the third sixteenth, where the opening starts again after it.
        Assert.Equal((4, new Tick(2760), CloseKind.Half), (dna.Cadences[0].Bar, dna.Cadences[0].At, dna.Cadences[0].Kind));
        Assert.Equal("Bar 4 · Am. A half close: the melody stops on the note E, not on the tonic, and the music waits to go on.", dna.Cadences[0].Explanation);
        // The chord of bar 8 is unsure, so the stop names none.
        Assert.Equal((8, new Tick(5280), CloseKind.Full), (dna.Cadences[1].Bar, dna.Cadences[1].At, dna.Cadences[1].Kind));
        Assert.Equal("Bar 8. A full close: the melody comes to the tonic (A), and the music comes to rest.", dna.Cadences[1].Explanation);
        Assert.Equal("4h 8 15h 19h 43h 53h 57h 61 69 87h 97h 101h 105", Said(dna));
    }

    [Fact]
    public void The_musicians_phrases_change_no_stop_and_no_idea()
    {
        ImportedPiece piece = Piece("Import/MusicXml/Fixtures/FurElise.musicxml");
        PieceDna without = Dna(piece, OwnPhrases.None);

        foreach (OwnPhrases own in new[] { Phrased.FurElise, Phrased.Own(100, 2761, 5281, 40001), Phrased.Own(75600) })
        {
            PieceDna with = Dna(piece, own);

            Assert.Equal(without.Cadences.Select(Read), with.Cadences.Select(Read));
            Assert.Equal(without.Ideas.Select(Places), with.Ideas.Select(Places));
        }

        static (Tick, CloseKind, string) Read(DnaCadence stop) => (stop.At, stop.Kind, stop.Explanation);
        static string Places(DnaIdea idea) => $"{idea.Summary} {string.Join(' ', idea.Occurrences.Select(static place => place.Span))}";
    }

    /// <summary>The stops of the pieces the tests have, "h" on tension. A new one in a real piece is checked by ear against its score.</summary>
    [Theory]
    [InlineData("Import/MusicXml/Starter/Petzold-Minuet-G.musicxml", "8h 16 24h 32")]
    [InlineData("Import/MusicXml/Starter/Tchaikovsky-Old-French-Song.musicxml", "8 16 24h 32")]
    [InlineData("Import/MusicXml/Starter/Chopin-Prelude-E-Minor.musicxml", "25")]
    [InlineData("Import/MusicXml/Starter/Bach-Prelude-C.musicxml", "35")]
    [InlineData("Experiments/Fixtures/ode-to-joy.musicxml", "4h 8")]
    [InlineData("Experiments/Fixtures/fur-elise-original.musicxml", "4h 8")]
    [InlineData("Import/Scan/Fixtures/homr-fur-elise-page1.musicxml", "4h 8 15h 19h")]
    [InlineData("Import/Scan/Fixtures/copisteria-promenade-page-1.musicxml", "")]
    [InlineData("Import/Midi/Fixtures/large-5000-notes.mid", "")]
    public void A_piece_stops_where_its_music_does_and_nowhere_else(string path, string stops) =>
        Assert.Equal(stops, Said(Dna(Piece(path), OwnPhrases.None)));

    [Fact]
    public void A_piece_with_no_notes_or_one_stops_nowhere()
    {
        Assert.Empty(PieceStops.Read([], MeterMap.Default, []));
        Assert.Empty(Stops([(60, 0, Bar)], []));
    }

    [Fact]
    public void A_held_tonic_stops_only_over_the_home_chord_reached_with_the_leading_note()
    {
        // D C B, then C held a bar; the left hand plays G, then C.
        (int, long, long)[] melody = [(62, 0, Quarter), (60, Quarter, Quarter), (62, 2 * Quarter, Quarter), (59, 3 * Quarter, Quarter), (60, Bar, Bar)];
        (int, long, long) dominant = (43, 0, Bar);

        Assert.Equal([(new Tick(Bar), CloseKind.Full)], Stops(melody, [dominant, (48, Bar, Bar), (52, Bar, Bar)]));
        Assert.Empty(Stops(melody, [dominant, (45, Bar, Bar), (52, Bar, Bar)]));
        Assert.Empty(Stops([.. melody.Select(static note => note.Item1 == 59 ? (57, note.Item2, note.Item3) : note)], [dominant, (48, Bar, Bar), (52, Bar, Bar)]));
    }

    [Fact]
    public void A_held_dominant_that_steps_home_at_once_is_on_the_way_and_no_stop()
    {
        (int, long, long)[] melody = [(64, 0, Quarter), (65, Quarter, Quarter), (64, 2 * Quarter, Quarter), (65, 3 * Quarter, Quarter), (62, Bar, Bar)];
        (int, long, long)[] under = [(48, 0, Bar), (43, Bar, Bar), (47, Bar, Bar), (48, 2 * Bar, Bar)];

        Assert.Equal([(new Tick(Bar), CloseKind.Half)], Stops([.. melody, (67, 2 * Bar, Quarter), (65, (2 * Bar) + Quarter, Quarter)], under));
        Assert.Empty(Stops([.. melody, (60, 2 * Bar, Quarter), (65, (2 * Bar) + Quarter, Quarter)], under));
    }

    [Fact]
    public void One_line_alone_stops_only_on_a_long_note_that_says_so_by_itself()
    {
        // Für Elise's right hand without the left: the theme's end in 8, and none on the A of bars 2, 6 or 17.
        ImportedPiece piece = Piece("Import/MusicXml/Fixtures/FurElise.musicxml");
        Note[] line = [.. MusicalIdeas.MelodyLine([.. piece.Notes.Where(static note => note.Hand?.Value == Hand.Right)])];
        Assert.Equal([(8, CloseKind.Full)], PieceStops.Read(line, piece.Meter, Dna(piece, OwnPhrases.None).Keys)
            .Select(stop => (piece.Meter.BarAt(stop.Arrival.Span.Onset).Number, stop.Kind)));

        // E D E F, a dotted C, D E F, G A G F, E D and C for half a bar: only the last C, half a bar long, after the D.
        (int, long, long)[] melody =
        [
            (64, 0, Quarter), (62, Quarter, Quarter), (64, 2 * Quarter, Quarter), (65, 3 * Quarter, Quarter),
            (60, Bar, 720), (62, Bar + 720, 240), (64, Bar + 960, Quarter), (65, Bar + 1440, Quarter),
            (67, 2 * Bar, Quarter), (69, (2 * Bar) + Quarter, Quarter), (67, (2 * Bar) + 960, Quarter), (65, (2 * Bar) + 1440, Quarter),
            (64, 3 * Bar, Quarter), (62, (3 * Bar) + Quarter, Quarter), (60, (3 * Bar) + 960, 960),
        ];
        Assert.Equal([(new Tick((3 * Bar) + 960), CloseKind.Full)], Stops(melody, []));

        // A held fifth may as well be the tonic chord's: no stop.
        (int, long, long)[] fifth = [.. melody.Take(4), (67, Bar, 960), (65, Bar + 960, Quarter)];
        Assert.Empty(Stops(fifth, []));
        // The musician's chord there says which it is.
        Assert.Equal([(new Tick(Bar), CloseKind.Half)], Stops(fifth, [], OwnReading.None.WithChord(OwnReadingTests.Chord(Bar, Bar + 960, 'G'))));
        Assert.Empty(Stops(fifth, [], OwnReading.None.WithChord(OwnReadingTests.Chord(Bar, Bar + 960, 'C'))));
    }

    [Theory]
    [InlineData(15)] // the leading note before the stop of bar 16
    [InlineData(16)]
    [InlineData(17)] // what the melody goes on with, by which its length is told
    public void A_stop_on_recognised_notes_still_to_check_is_left_out(int open)
    {
        ImportedPiece piece = Piece("Import/MusicXml/Starter/Petzold-Minuet-G.musicxml");
        Note[] recognised = [.. piece.Notes.Select(static note => note with { Attribution = new Attribution(Provenance.Detected, 0.8) })];
        PieceDna dna = PieceDna.Build(recognised, piece.Meter, piece.Keys, piece.End, null, null);

        Assert.Equal("8h 24h 32", Said(NoteDoubt.Of(recognised, piece.Meter, [open]).On(dna)));
    }

    [Fact]
    public void A_stop_left_alone_rests_on_the_whole_opening_that_starts_again()
    {
        // An opening of two bars, two half notes and four quarters, comes back in bars 5 and 6 with nothing under bar 5.
        (int, long, long)[] opening = [(72, 0, 960), (79, 960, 960), (81, Bar, Quarter), (83, Bar + Quarter, Quarter), (84, Bar + 960, Quarter), (79, Bar + 1440, Quarter)];
        (int, long, long)[] between = [(76, 2 * Bar, Quarter), (77, (2 * Bar) + Quarter, Quarter), (76, (2 * Bar) + 960, Quarter), (77, (2 * Bar) + 1440, Quarter), (76, 3 * Bar, Quarter), (77, (3 * Bar) + Quarter, Quarter), (76, (3 * Bar) + 960, Quarter), (74, (3 * Bar) + 1440, Quarter)];
        (int, long, long)[] again = [.. opening.Select(static note => (note.Item1, note.Item2 + (4 * Bar), note.Item3))];
        Note[] notes = InHands([.. opening, .. between, .. again], [(48, 0, Bar), (48, Bar, Bar), (48, 2 * Bar, Bar), (43, 3 * Bar, Bar), (48, 5 * Bar, Bar)]);

        PieceStop stop = Assert.Single(Read(notes), static stop => stop.Arrival.Span.Onset.Value < 4 * Bar);

        Assert.Equal((new Tick((3 * Bar) + 1440), CloseKind.Half), (stop.Arrival.Span.Onset, stop.Kind));
        Assert.Superset(notes.Where(static note => note.Hand!.Value == Hand.Right && note.Span.Onset.Value >= 4 * Bar).Select(static note => note.Id).ToHashSet(), stop.NoteIds.ToHashSet());
    }

    [Fact]
    public void A_stop_is_titled_by_the_name_the_musician_gave_its_phrase()
    {
        ImportedPiece piece = Piece("Import/MusicXml/Fixtures/FurElise.musicxml");
        var own = OwnPhrases.Of(OwnPhrases.InRow([new Tick(2880), new Tick(5760)]), [], [new PhraseName(Tick.Zero, "Тема")], [], null);

        Assert.Equal(["Тема: half close", "Full close"], Dna(piece, own).Cadences.Take(2).Select(static stop => stop.Title));
    }

    private static ImportedPiece Piece(string path) =>
        PieceImporter.Import(Path.GetFileName(path), File.ReadAllBytes(Path.Combine([AppContext.BaseDirectory, .. path.Split('/')]))).Piece!;

    private static PieceDna Dna(ImportedPiece piece, OwnPhrases own) =>
        PieceDna.Build(piece.Notes, piece.Meter, piece.Keys, piece.End, null, null, default, PieceStructure.Of(piece.Notes, piece.Meter, own, piece.End, KeySignature.InForce(piece.Keys, Tick.Zero)));

    private static string Said(PieceDna dna) => string.Join(' ', dna.Cadences.Select(static stop => $"{stop.Bar}{(stop.Kind == CloseKind.Half ? "h" : "")}"));

    /// <summary>The stops of a right and a left hand in C major, 4/4.</summary>
    private static IEnumerable<(Tick, CloseKind)> Stops((int Pitch, long Onset, long Length)[] right, (int Pitch, long Onset, long Length)[] left, OwnReading? own = null) =>
        [.. Read(InHands(right, left), own).Select(static stop => (stop.Arrival.Span.Onset, stop.Kind))];

    private static Note[] InHands((int Pitch, long Onset, long Length)[] right, (int Pitch, long Onset, long Length)[] left) =>
        [.. right.Select(static (note, i) => One($"r{i}", note, Hand.Right)), .. left.Select(static (note, i) => One($"l{i}", note, Hand.Left))];

    private static IReadOnlyList<PieceStop> Read(Note[] notes, OwnReading? own = null) =>
        PieceStops.Read(notes, MeterMap.Default, PieceDna.HarmonyOf(notes, MeterMap.Default, [new KeySignature(Tick.Zero, 0, KeyMode.Major)], notes.Max(static note => note.Span.End)).Keys, own);

    private static Note One(string id, (int Pitch, long Onset, long Length) note, Hand hand) => new()
    {
        Id = id,
        Pitch = new Pitch(note.Pitch),
        Span = new TickSpan(new Tick(note.Onset), note.Length),
        Velocity = 80,
        Track = hand == Hand.Right ? 0 : 1,
        Hand = new Attributed<Hand>(hand, Attribution.Imported),
        Attribution = Attribution.Imported,
    };
}