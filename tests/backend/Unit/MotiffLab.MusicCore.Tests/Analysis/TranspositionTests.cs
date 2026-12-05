using System.Xml.Linq;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The piece in another key (version 0.5, #351): the notes moved by the interval between the tonics, nothing else about
/// them changed, the key signatures moved by as many fifths, and the moved notes written as the original ones were.
/// </summary>
public class TranspositionTests
{
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";

    private static readonly MusicalKey s_aMinor = new(0, KeyMode.Minor);

    private static MusicXmlImport FurElise() =>
        MusicXmlImporter.Import(File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", "fur-elise-original.musicxml")));

    private static KeyChange[] Keys(MusicXmlImport piece) => [.. piece.KeySignatures.Where(key => key.Track == 0).Select(key => new KeyChange(key.At, Math.Clamp(key.Fifths, -7, 7)))];

    /// <summary>The first five notes of the melody as written: letter, accidental shown or implied, octave.</summary>
    private static string[] Opening(TransposedPiece moved, MusicXmlImport piece)
    {
        GeneratedNotation notation = NotationGenerator.Generate(moved.Notes, piece.Meter, moved.Keys, piece.End, spelling: moved.Spelling);
        Dictionary<string, XElement> written = XDocument.Parse(notation.Mei).Descendants(s_mei + "note")
            .ToDictionary(note => (string)note.Attribute(XNamespace.Xml + "id")!);
        return [.. moved.Notes.OrderBy(note => note.Span.Onset).ThenByDescending(note => note.Pitch.MidiNumber).DistinctBy(note => note.Span.Onset).Take(5)
            .Select(note => written[note.Id])
            .Select(note => $"{(string?)note.Attribute("pname")}{(string?)note.Attribute("accid") ?? (string?)note.Attribute("accid.ges")}{(string?)note.Attribute("oct")}")];
    }

    [Theory]
    [InlineData(-3, 3)]
    [InlineData(2, 2)]
    [InlineData(3, -3)]
    [InlineData(-6, -6)]
    public void A_minor_moves_the_nearer_way(int fifths, int semitones)
    {
        Assert.Equal(semitones, Transposition.Semitones(s_aMinor, new MusicalKey(fifths, KeyMode.Minor)));
    }

    [Fact]
    public void Fur_elise_in_c_minor_moves_up_a_minor_third_and_only_its_pitches_change()
    {
        MusicXmlImport piece = FurElise();

        TransposedPiece moved = Transposition.Of(piece.Notes, Keys(piece), s_aMinor, new MusicalKey(-3, KeyMode.Minor));

        Assert.Equal(3, moved.Semitones);
        Assert.Equal(piece.Notes.Count, moved.Notes.Count);
        Assert.All(piece.Notes.Zip(moved.Notes), pair =>
        {
            Assert.Equal(pair.First.Id, pair.Second.Id);
            Assert.Equal(pair.First.Span, pair.Second.Span);
            Assert.Equal(pair.First.Hand, pair.Second.Hand);
            Assert.Equal(pair.First.Attribution, pair.Second.Attribution);
            Assert.Equal(pair.First.Pitch.MidiNumber + 3, pair.Second.Pitch.MidiNumber);
        });
        Assert.Equal([-3], moved.Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void The_moved_notes_keep_their_spelling_e_d_sharp_becomes_g_f_sharp_in_c_minor_and_f_sharp_e_sharp_in_b_minor()
    {
        MusicXmlImport piece = FurElise();

        Assert.Equal(["e5", "ds5", "e5", "ds5", "e5"], Opening(Transposition.Of(piece.Notes, Keys(piece), s_aMinor, s_aMinor), piece));
        Assert.Equal(["g5", "fs5", "g5", "fs5", "g5"], Opening(Transposition.Of(piece.Notes, Keys(piece), s_aMinor, new MusicalKey(-3, KeyMode.Minor)), piece));
        Assert.Equal(["fs5", "es5", "fs5", "es5", "fs5"], Opening(Transposition.Of(piece.Notes, Keys(piece), s_aMinor, new MusicalKey(2, KeyMode.Minor)), piece));
    }

    [Theory]
    [InlineData(0, 2, 2)]
    [InlineData(2, 5, 1)]
    [InlineData(0, 3, -3)]
    [InlineData(1, 6, 7)]
    [InlineData(5, 4, -3)]
    [InlineData(0, -2, -2)]
    [InlineData(0, 6, 6)]
    [InlineData(0, -6, -6)]
    [InlineData(1, -6, -5)]
    [InlineData(2, 6, -4)]
    public void A_key_signature_moves_by_the_fifths_of_the_interval_written_with_seven_sharps_or_flats_at_most(int fifths, int semitones, int moved)
    {
        Assert.Equal(moved, Transposition.Moved(fifths, semitones));
    }

    [Fact]
    public void The_key_signature_follows_the_new_key()
    {
        MusicXmlImport piece = FurElise();
        TransposedPiece moved = Transposition.Of(piece.Notes, Keys(piece), s_aMinor, new MusicalKey(2, KeyMode.Minor));

        XDocument mei = XDocument.Parse(NotationGenerator.Generate(moved.Notes, piece.Meter, moved.Keys, piece.End, spelling: moved.Spelling).Mei);

        Assert.Equal("2s", (string?)mei.Descendants(s_mei + "scoreDef").First().Attribute("keysig"));
    }

    [Fact]
    public void A_section_beyond_seven_sharps_is_written_in_its_enharmonic_key_one_letter_apart()
    {
        // E major with a section in C♯ major, moved to F♯ major: the section would need nine sharps, so it is E♭ major.
        Note sharp = Note(61, 1920);
        TransposedPiece moved = Transposition.Of([Note(64, 0), sharp], [new KeyChange(Tick.Zero, 4), new KeyChange(new Tick(1920), 7)], new MusicalKey(4, KeyMode.Major), new MusicalKey(6, KeyMode.Major));

        Assert.Equal([6, -3], moved.Keys.Select(key => key.Fifths));
        SpelledPitch section = moved.Spelling.Spell(moved.Notes[1], -3);
        Assert.Equal(new SpelledPitch(2, -1, 4), section);
        Assert.Equal(new SpelledPitch(3, 1, 4), moved.Spelling.Spell(moved.Notes[0], 6));
    }

    [Fact]
    public void A_change_of_mode_is_not_a_transposition()
    {
        Assert.Throws<ArgumentException>(() => Transposition.Of([], [], s_aMinor, new MusicalKey(0, KeyMode.Major)));
    }

    [Fact]
    public void The_same_piece_gives_the_same_result()
    {
        MusicXmlImport piece = FurElise();
        MusicalKey cMinor = new(-3, KeyMode.Minor);

        Assert.Equal(Opening(Transposition.Of(piece.Notes, Keys(piece), s_aMinor, cMinor), piece), Opening(Transposition.Of(piece.Notes, Keys(piece), s_aMinor, cMinor), piece));
    }

    /// <summary>Für Elise's opening E and D♯ in each of the twelve keys the view moves to: as the original was, by letters.</summary>
    [Theory]
    [InlineData(0, 2, 0, 1, 1)]
    [InlineData(1, 3, 0, 2, 0)]
    [InlineData(2, 3, 1, 2, 1)]
    [InlineData(3, 4, 0, 3, 1)]
    [InlineData(4, 4, 1, 3, 2)]
    [InlineData(5, 5, 0, 4, 1)]
    [InlineData(-1, 1, 1, 0, 2)]
    [InlineData(-2, 1, 0, 0, 1)]
    [InlineData(-3, 0, 1, 6, 1)]
    [InlineData(-4, 0, 0, 6, 0)]
    [InlineData(-5, 6, 0, 5, 1)]
    [InlineData(-6, 6, -1, 5, 0)]
    public void Fur_elise_by_semitones_keeps_its_notes_moves_its_key_signature_and_spells_d_sharp_as_the_interval_moves_it(int semitones, int eStep, int eAlter, int sharpStep, int sharpAlter)
    {
        MusicXmlImport piece = FurElise();

        TransposedPiece moved = Transposition.By(piece.Notes, Keys(piece), semitones);

        Assert.All(piece.Notes.Zip(moved.Notes), pair =>
        {
            Assert.Equal((pair.First.Id, pair.First.Span, pair.First.Hand, pair.First.Attribution), (pair.Second.Id, pair.Second.Span, pair.Second.Hand, pair.Second.Attribution));
            Assert.Equal(pair.First.Pitch.MidiNumber + semitones, pair.Second.Pitch.MidiNumber);
        });
        int fifths = Transposition.Moved(0, semitones);
        Assert.Equal([fifths], moved.Keys.Select(key => key.Fifths));
        Note[] opening = [.. moved.Notes.OrderBy(note => note.Span.Onset).ThenByDescending(note => note.Pitch.MidiNumber).DistinctBy(note => note.Span.Onset).Take(2)];
        Assert.Equal((eStep, eAlter), Written(moved.Spelling.Spell(opening[0], fifths)));
        Assert.Equal((sharpStep, sharpAlter), Written(moved.Spelling.Spell(opening[1], fifths)));
    }

    private static (int Step, int Alter) Written(SpelledPitch spelled) => (spelled.Step, spelled.Alter);

    [Fact]
    public void Three_semitones_up_then_three_down_is_the_piece_as_written()
    {
        MusicXmlImport piece = FurElise();
        TransposedPiece up = Transposition.By(piece.Notes, Keys(piece), 3);

        TransposedPiece back = Transposition.By(up.Notes, up.Keys, -3);

        Assert.Equal(piece.Notes, back.Notes);
        Assert.Equal(Keys(piece), back.Keys);
    }

    [Theory]
    [InlineData(-12)]
    [InlineData(-5)]
    [InlineData(6)]
    [InlineData(12)]
    public void Every_section_moves_its_own_key_signature_and_a_piece_with_none_keeps_none(int semitones)
    {
        KeyChange[] keys = [new(Tick.Zero, -1), new(new Tick(1920), 2)];

        Assert.Equal([Transposition.Moved(-1, semitones), Transposition.Moved(2, semitones)], Transposition.By([Note(60, 0), Note(62, 1920)], keys, semitones).Keys.Select(key => key.Fifths));
        Assert.Empty(Transposition.By([Note(60, 0)], [], semitones).Keys);
    }

    [Theory]
    [InlineData(12, 127, 12)]
    [InlineData(-12, 115, 0)]
    public void The_highest_and_lowest_notes_stay_in_range_and_keep_their_letters(int semitones, int highest, int lowest)
    {
        TransposedPiece moved = Transposition.By([Note(127, 0), Note(0, 480)], [], semitones);

        Assert.Equal([highest, lowest], moved.Notes.Select(note => note.Pitch.MidiNumber));
        Assert.Equal(new SpelledPitch(4, 0, (highest / 12) - 1), moved.Spelling.Spell(moved.Notes[0], 0));
        Assert.Equal(new SpelledPitch(0, 0, (lowest / 12) - 1), moved.Spelling.Spell(moved.Notes[1], 0));
    }

    [Fact]
    public void A_note_moved_an_octave_more_as_the_guitar_folds_it_keeps_its_letter()
    {
        MusicXmlImport piece = FurElise();
        TransposedPiece moved = Transposition.By(piece.Notes, Keys(piece), 3);
        Note sharp = moved.Notes.OrderBy(note => note.Span.Onset).ThenByDescending(note => note.Pitch.MidiNumber).DistinctBy(note => note.Span.Onset).ElementAt(1);

        SpelledPitch folded = moved.Spelling.Spell(sharp with { Pitch = new Pitch(sharp.Pitch.MidiNumber - 12) }, -3);

        Assert.Equal(folded with { Octave = folded.Octave + 1 }, moved.Spelling.Spell(sharp, -3));
        Assert.Equal((3, 1), Written(folded));
    }

    private static Note Note(int midi, long onset) => new()
    {
        Id = $"n_{onset}",
        Pitch = new Pitch(midi),
        Span = new TickSpan(new Tick(onset), 480),
        Velocity = 64,
        Track = 0,
        Attribution = Attribution.Imported,
    };
}