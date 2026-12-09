using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Guitar.GuitarFixtures;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>The guitar version of Für Elise (decision record 0038): the prototype's numbers, and every note playable where it is laid.</summary>
public class GuitarVersionTests
{
    /// <summary>The levels and strategies, by name (the engine's types are internal).</summary>
    public static TheoryData<string, string> Requests => new()
    {
        { "Melody", "Comfortable" },
        { "Melody", "Low" },
        { "MelodyAndBass", "Comfortable" },
        { "MelodyAndBass", "Low" },
        { "MelodyAndChords", "Comfortable" },
    };

    private static GuitarVersion Of(string level, string strategy) => Of(Enum.Parse<GuitarLevel>(level), Enum.Parse<FingeringStrategy>(strategy));

    private static GuitarVersion Of(GuitarLevel level, FingeringStrategy strategy = FingeringStrategy.Comfortable, int? capo = null) =>
        GuitarVersion.Of(FurElise.Notes, FurElise.Meter, FurEliseKey, new GuitarRequest(level, capo, strategy));

    [Fact]
    public void Fur_Elises_melody_is_the_prototypes_an_octave_lower_with_twenty_notes_folded()
    {
        GuitarVersion version = Of(GuitarLevel.Melody);

        Assert.Equal(463, version.Melody.Notes.Count);
        Assert.Equal(-12, version.Melody.Shift);
        Assert.Equal(20, version.Melody.Folded.Count);
        Assert.False(version.Melody.SingleLine);
        Assert.All(version.Notes, note => Assert.Equal(GuitarVoice.Melody, note.Line.Voice));
        Assert.All(version.Melody.Notes, note => Assert.Equal(Provenance.Inferred, note.Note.Attribution.Provenance));
        Assert.Empty(version.Counts.ArpeggioBars);
    }

    [Fact]
    public void Fur_Elises_bass_is_one_note_a_chord_in_a_bar_in_the_guitars_lowest_octave()
    {
        GuitarVersion version = Of(GuitarLevel.MelodyAndBass);
        int lowest = GuitarInstrument.Standard.Lowest(0);

        Assert.InRange(version.Bass.Count, 80, 100);
        Assert.All(version.Bass, note => Assert.InRange(note.Pitch, lowest, lowest + 12));
        Assert.All(version.Bass, note => Assert.Equal(0, note.Moved % 12));
        Assert.All(version.Bass, note => Assert.Equal(Provenance.Inferred, note.Note.Attribution.Provenance));
        Assert.Equal(version.Bass.Count, version.Notes.Count(note => note.Line.Voice == GuitarVoice.Bass) + version.Counts.BassLeftOut);
        Assert.Contains(version.Facts(FurElise.Meter, Words.English), fact => fact.Id == "guitar.bass");
    }

    [Fact]
    public void Fur_Elises_chords_are_at_the_lead_sheets_pace_mostly_open_shapes_with_no_capo()
    {
        GuitarVersion version = Of(GuitarLevel.MelodyAndChords);

        Assert.Equal(0, version.Capo);
        Assert.InRange(version.Chords.Count, 60, 94);
        Assert.True(version.Chords.Count(chord => chord.Shape.IsEasy) * 4 >= version.Chords.Count * 3);
        Assert.Equal("Am", version.Chords[0].Chord.Symbol(version.Key));
        // Bar 14's E chord carries the D♯ only as a neighbour note in the left hand: it is named E, as the prototype names it
        // (since v1.19 the chord finder reads it so, the E of bar 13 lasting through the turn, E-hmap-1).
        TickSpan bar14 = FurElise.Meter.GetBar(14).Span;
        GuitarChord[] sounding = [.. version.Chords.Where(chord => chord.Span.Onset < bar14.End && chord.Span.End > bar14.Onset)];
        Assert.Contains(sounding, chord => chord.Chord == new ChordLabel(4, ChordQuality.Major));
        Assert.DoesNotContain(sounding, chord => chord.Chord.Quality == ChordQuality.Major7);
    }

    [Theory]
    [MemberData(nameof(Requests))]
    public void Every_note_is_on_the_fretboard_at_its_pitch(string level, string strategy)
    {
        GuitarVersion version = Of(level, strategy);
        GuitarInstrument guitar = version.Instrument;

        Assert.All(version.Notes, note =>
        {
            Assert.InRange(note.Position.Fret, 0, guitar.Frets - version.Capo);
            Assert.Equal(note.Line.Pitch, guitar.PitchAt(note.Position, version.Capo));
            Assert.All(note.Alternatives, other => Assert.Equal(note.Line.Pitch, guitar.PitchAt(other, version.Capo)));
            Assert.DoesNotContain(note.Position, note.Alternatives);
        });
        Assert.All(version.Melody.Notes, note => Assert.InRange(note.Pitch, GuitarLines.MelodyLow, GuitarLines.MelodyHigh));
    }

    [Theory]
    [MemberData(nameof(Requests))]
    public void At_every_onset_the_hand_can_hold_what_sounds_and_the_melody_is_on_top(string level, string strategy)
    {
        GuitarVersion version = Of(level, strategy);

        foreach (Tick at in version.Notes.Select(note => note.Note.Span.Onset).Distinct())
        {
            FrettedNote[] sounding = [.. version.Notes.Where(note => note.Note.Span.Onset <= at && at < note.Note.Span.End)];
            Assert.Equal(sounding.Length, sounding.Select(note => note.Position.String).Distinct().Count());
            Assert.True(sounding.Count(note => note.Position.Fret > 0) <= Fretboard.MaxFingers, $"fingers at {at.Value}");
            Assert.True(Fretboard.StretchOf([.. sounding.Select(note => note.Position)]) <= Fretboard.MaxStretch, $"stretch at {at.Value}");
            if (sounding.FirstOrDefault(note => note.Line.Voice == GuitarVoice.Melody) is { } melody)
            {
                Assert.Equal(sounding.Max(note => note.Line.Pitch), melody.Line.Pitch);
                Assert.Equal(sounding.Min(note => note.Position.String), melody.Position.String);
            }
        }
    }

    [Theory]
    [InlineData("Melody")]
    [InlineData("MelodyAndBass")]
    public void Comfortable_plays_the_opening_in_open_position(string level)
    {
        GuitarVersion version = Of(level, "Comfortable");
        FrettedNote[] opening = [.. version.Notes.Where(note => FurElise.Meter.BarAt(note.Note.Span.Onset).Number <= 8)];

        // E4 and D♯4 a semitone apart: the open 1st string and the 4th fret of the 2nd, the highest fret the open position
        // needs; open strings do not move the hand, so bars 2–8 stay by the nut (before, the A minor bars went to the 5th fret).
        Assert.All(opening, note => Assert.InRange(note.Position.Fret, 0, 4));
        if (version.Bass.Count > 0)
        {
            FrettedNote bass = opening.First(note => note.Line.Voice == GuitarVoice.Bass);
            Assert.Equal(new FretPosition(5, 0), bass.Position);
        }
    }

    [Fact]
    public void Open_strings_do_not_move_the_hand()
    {
        static (int Low, int High)? Hand(params (int String, int Fret)[] positions) =>
            Fretboard.HandOf([.. positions.Select(static position => new FretPosition(position.String, position.Fret))]);

        Assert.Equal(0, Fretboard.Shift(Hand((2, 4)), Hand((5, 0), (4, 2), (2, 1))));
        Assert.Null(Hand((1, 0), (5, 0)));
        Assert.Equal(4, Fretboard.Shift(Hand((2, 1)), Hand((3, 5), (2, 8))));
    }

    [Theory]
    [InlineData("Comfortable")]
    [InlineData("Low")]
    public void A_bass_is_let_go_only_where_the_hand_cannot_hold_it(string strategy)
    {
        GuitarVersion version = Of("MelodyAndBass", strategy);

        foreach (FrettedNote cut in version.Notes.Where(note => note.Line.Voice == GuitarVoice.Bass && note.Note.Span.End < version.Bass.Single(line => line.Id == note.Line.Id).Note.Span.End))
        {
            Tick at = cut.Note.Span.End;
            FrettedNote[] sounding = [.. version.Notes.Where(note => note != cut && note.Note.Span.Onset <= at && at < note.Note.Span.End)];
            Assert.False(
                Fretboard.Playable([.. sounding.Select(note => note.Line), cut.Line], [.. sounding.Select(note => note.Position), cut.Position]),
                $"{cut.Line.Id} is let go at {at.Value} though the hand could hold it");
        }
    }

    [Fact]
    public void The_same_notes_and_request_give_the_same_version()
    {
        GuitarVersion first = Of(GuitarLevel.MelodyAndBass, FingeringStrategy.Low);
        GuitarVersion second = Of(GuitarLevel.MelodyAndBass, FingeringStrategy.Low);

        Assert.Equal(first.Notes.Select(note => (note.Note.Id, note.Position, note.Note.Span)), second.Notes.Select(note => (note.Note.Id, note.Position, note.Note.Span)));
        Assert.Equal(first.Facts(FurElise.Meter, Words.English).Select(fact => fact.Text), second.Facts(FurElise.Meter, Words.English).Select(fact => fact.Text));
    }

    [Fact]
    public void Low_keeps_the_hand_nearer_the_nut_than_comfortable()
    {
        static double Average(GuitarVersion version) => version.Notes.Average(note => note.Position.Fret);

        Assert.True(Average(Of(GuitarLevel.Melody, FingeringStrategy.Low)) <= Average(Of(GuitarLevel.Melody)));
    }

    [Fact]
    public void A_capo_asked_for_is_kept_and_the_frets_count_from_it()
    {
        GuitarVersion version = Of(GuitarLevel.Melody, capo: 3);

        Assert.Equal(3, version.Capo);
        Assert.Contains(version.Facts(FurElise.Meter, Words.English), fact => fact.Id == "guitar.capo" && fact.Text.Contains("fret 3", StringComparison.Ordinal));
        Assert.All(version.Notes, note =>
        {
            Assert.InRange(note.Position.Fret, 0, version.Instrument.Frets - 3);
            Assert.Equal(note.Line.Pitch, version.Instrument.PitchAt(note.Position, 3));
            Assert.Equal(note.Line.Pitch, version.Instrument.Open(note.Position.String, 0) + 3 + note.Position.Fret);
        });
    }

    [Fact]
    public void The_facts_say_what_was_done_in_russian_and_english()
    {
        GuitarVersion version = Of(GuitarLevel.MelodyAndChords);
        PlacedFact[] english = [.. version.Facts(FurElise.Meter, Words.English)];
        PlacedFact[] russian = [.. version.Facts(FurElise.Meter, Words.Russian)];

        Assert.Equal(english.Select(fact => fact.Id), russian.Select(fact => fact.Id));
        Assert.Equal(["guitar.melody", "guitar.folded", "guitar.chords", "guitar.seventh", "guitar.capo", "guitar.highest"], english.Select(fact => fact.Id).Take(6));
        Assert.Equal("The melody is the top voice of the right hand: 463 notes, an octave lower than written.", english[0].Text);
        Assert.Equal("Мелодия — верхний голос правой руки: 463 ноты, на октаву ниже написанного.", russian[0].Text);
        Assert.Equal(20, english[1].Places[0].NoteIds.Count);
        Assert.Contains($"The highest fret is {version.Counts.HighestFret}", english.Single(fact => fact.Id == "guitar.highest").Text, StringComparison.Ordinal);
    }
}