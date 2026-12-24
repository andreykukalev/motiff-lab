using MotiffLab.MusicCore.Import.Vector;


namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// The pitches of a drawn page: its key and meter changes, each case the first PDFs players bought
/// were misread at (#1133) drawn on its own.
/// </summary>
public class PitchReadingTests
{
    private static void Key(DrawnPage page, double x, MusicGlyph sign, params int[] steps)
    {
        for (int index = 0; index < steps.Length; index++)
        {
            page.Glyph(sign, x + (index * 5), steps[index]);
        }
    }

    [Fact]
    public void A_key_sign_a_step_off_its_place_still_counts()
    {
        DrawnPage page = DrawnPage.TwoBars();
        // Three flats, the third on the B line, as Musicnotes prints it.
        Key(page, 45, MusicGlyph.AccidentalFlat, 4, 7, 4);
        page.Whole(80, 3);
        page.Whole(200, 4);

        Assert.Equal(-3, page.Piece().Keys[0].Fifths);
    }

    [Fact]
    public void A_key_and_a_meter_after_the_last_bar_line_are_the_next_systems_and_no_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(150, 250);
        page.Whole(80, 3);
        page.Whole(180, 4);
        Key(page, 255, MusicGlyph.AccidentalSharp, 8, 5);
        page.Glyph(MusicGlyph.TimeSig2, 275, 6);
        page.Glyph(MusicGlyph.TimeSig4, 275, 2);
        page.BarLine(300);
        page.System();
        Key(page, 45, MusicGlyph.AccidentalSharp, 8, 5);
        page.Glyph(MusicGlyph.TimeSig2, 60, 6);
        page.Glyph(MusicGlyph.TimeSig4, 60, 2);
        page.BarLine(300);
        page.Note(100, up: true, [1], MusicGlyph.NoteheadHalf);

        VectorPageReading read = page.Read();
        Assert.Equal(3, read.Bars);
        Assert.Empty(read.Doubtful);
        Assert.Equal("0:A4/1920 1920:B4/1920 3840:F♯4/960", page.Notes());
    }

    [Fact]
    public void A_key_between_a_double_bar_line_and_a_repeat_is_no_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(150, 190, 300);
        page.Whole(80, 3);
        Key(page, 160, MusicGlyph.AccidentalFlat, 4, 7);
        page.Whole(220, 4);

        Assert.Equal(2, page.Read().Bars);
        Assert.Equal("0:A4/1920 1920:A♯4/1920", page.Notes());
    }

    [Fact]
    public void One_sign_after_a_bar_line_is_a_key_when_no_note_stands_at_its_height()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        page.Whole(200, 1);
        DrawnPage own = DrawnPage.TwoBars();
        own.Whole(80, 3);
        own.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        own.Whole(183, 4);

        Assert.Equal([0, -1], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Equal([0], own.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void One_sign_well_clear_of_the_first_note_is_a_key_though_the_note_is_at_its_height()
    {
        // C to F, the bar starting on B flat: LilyPond leaves two and a half spaces after a key.
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        page.Whole(193, 4);

        Assert.Equal([0, -1], page.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void A_natural_printed_over_the_staff_is_no_key()
    {
        DrawnPage page = DrawnPage.TwoBars();
        Key(page, 45, MusicGlyph.AccidentalFlat, 4, 7, 3);
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalNatural, 180, 12, size: 0.7);
        page.Whole(190, 4);

        Assert.Equal([-3], page.Piece().Keys.Select(key => key.Fifths));
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_last_bar_with_a_sign_not_read_is_still_a_bar(bool clef)
    {
        // A repeated bar's sign, say, which the reader does not know: the bar stands empty.
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 60.0, 160, 260 })
        {
            page.Whole(x, 4);
        }

        if (clef)
        {
            page.Glyph(MusicGlyph.ClefF, 425, 6);
        }

        Assert.Equal(4, page.Read().Bars);
    }

    [Fact]
    public void The_sign_over_a_note_is_not_read_as_the_notes_and_is_doubted()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 81, 14, size: 0.7);
        page.Whole(200, 4);

        Assert.Equal([1], page.Read().Doubtful);
        Assert.Equal("0:A4/1920 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_key_of_one_sign_close_before_the_first_chords_accidental_is_a_key()
    {
        // E minor, its first chord B D sharp F sharp: a key to doubt at first, sure where the system before had it.
        DrawnPage page = DrawnPage.TwoBars();
        for (int system = 0; system < 2; system++)
        {
            if (system > 0)
            {
                page.System();
                page.BarLine(170, 300);
            }

            page.Glyph(MusicGlyph.ClefG, 42, 2);
            page.Glyph(MusicGlyph.AccidentalSharp, 60, 8);
            page.Glyph(MusicGlyph.AccidentalSharp, 68.5, 6);
            page.Note(74, up: true, [4, 6, 8], MusicGlyph.NoteheadHalf);
            page.Glyph(MusicGlyph.RestHalf, 120, 4);
            page.Whole(200, 8);
        }

        Assert.Equal(4, page.Piece().Notes.Count(note => note.Pitch.ToString() == "F♯5"));
        Assert.Equal([1, 2], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    public void An_accidental_of_the_first_chord_is_no_third_sign_of_a_key(int staves)
    {
        // D major, then G and A sharp: the sharp stands near where the key's third would. The other staff makes it sure.
        var page = new DrawnPage(right: 300, staves);
        page.BarLine(170, 300);
        Key(page, 45, MusicGlyph.AccidentalSharp, 8, 5);
        page.Glyph(MusicGlyph.AccidentalSharp, 58.5, 3);
        page.Glyph(MusicGlyph.NoteheadWhole, 67, 2);
        page.Glyph(MusicGlyph.NoteheadWhole, 67, 3);
        page.Whole(200, 2);
        if (staves == 2)
        {
            page.Glyph(MusicGlyph.AccidentalSharp, 45, 6, staff: 1);
            page.Glyph(MusicGlyph.AccidentalSharp, 50, 3, staff: 1);
            page.Whole(67, 4, staff: 1);
            page.Whole(200, 4, staff: 1);
        }

        Assert.Equal([2], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Contains("1920:G4/1920", page.Notes(), StringComparison.Ordinal);
        Assert.Equal(staves == 1 ? [1, 2] : [], page.Read().Doubtful);
    }

    [Fact]
    public void A_new_key_clear_of_the_notes_is_the_new_one_though_its_last_sign_is_at_the_first_notes_height()
    {
        // G major, then D major at the second system's start, on C sharp.
        DrawnPage page = DrawnPage.TwoBars();
        Key(page, 45, MusicGlyph.AccidentalSharp, 8);
        page.Whole(80, 3);
        page.Whole(200, 5);
        page.System();
        page.BarLine(170, 300);
        Key(page, 45, MusicGlyph.AccidentalSharp, 8, 5);
        page.Whole(64.5, 5);
        page.Whole(200, 5);

        Assert.Equal("0:A4/1920 1920:C5/1920 3840:C♯5/1920 5760:C♯5/1920", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_part_in_a_key_of_its_own_keeps_it()
    {
        // A horn in F over a piano in C, starting on F sharp.
        var page = new DrawnPage(right: 300, staves: 3);
        page.BarLine(170, 300);
        Key(page, 45, MusicGlyph.AccidentalSharp, 8);
        page.Whole(59.5, 8);
        page.Whole(200, 8);
        foreach (int staff in new[] { 1, 2 })
        {
            page.Whole(59.5, 4, staff);
            page.Whole(200, 4, staff);
        }

        Assert.Equal(2, page.Piece().Notes.Count(note => note.Pitch.ToString() == "F♯5"));
        Assert.Empty(page.Read().Doubtful);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    public void The_accidentals_of_a_chord_after_a_bar_line_are_no_key(int staves)
    {
        // C sharp, F sharp and A sharp, one beside the other as in a key, in both hands.
        var page = new DrawnPage(right: 440, staves);
        page.BarLine(140, 300, 440);
        for (int staff = 0; staff < staves; staff++)
        {
            int down = 2 * staff;
            page.Whole(60, 4, staff);
            foreach ((double x, int step) in new[] { (146.0, 8), (151.5, 5), (157, 10) })
            {
                page.Glyph(MusicGlyph.AccidentalSharp, x, step - down, staff);
                page.Whole(163, step - down, staff);
            }

            page.Whole(320, 8 - down, staff);
        }

        Assert.Equal([0], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Contains("3840:F5/1920", page.Notes(), StringComparison.Ordinal);
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void One_natural_cancels_no_key_of_three_flats()
    {
        DrawnPage page = DrawnPage.TwoBars();
        Key(page, 45, MusicGlyph.AccidentalFlat, 4, 7, 3);
        page.Whole(90, 2);
        page.Glyph(MusicGlyph.AccidentalNatural, 176, 3);
        page.Note(186, up: true, [3], MusicGlyph.NoteheadHalf);
        page.Note(240, up: true, [4], MusicGlyph.NoteheadHalf);

        Assert.Equal("0:G4/1920 1920:A4/960 2880:A♯4/960", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_key_close_before_a_note_at_its_height_is_told_by_the_other_staff()
    {
        // C to G inside a system, the treble starting on F right after its sign.
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 240, 440);
        foreach (int staff in new[] { 0, 1 })
        {
            page.Whole(60, 4, staff);
            page.Glyph(MusicGlyph.AccidentalSharp, 146, staff == 0 ? 8 : 6, staff);
            page.Whole(155, staff == 0 ? 8 : 4, staff);
            page.Whole(260, staff == 0 ? 1 : 6, staff);
        }

        Assert.Contains("1920:F♯5/1920 3840:F♯3/1920 3840:F♯4/1920", page.Notes(), StringComparison.Ordinal);
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_lone_sign_a_little_before_its_note_is_a_guess_for_all_it_holds()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 42, 2);
        page.Glyph(MusicGlyph.AccidentalSharp, 60, 8);
        page.Whole(68, 8);
        page.Whole(200, 8);

        Assert.Equal("0:F♯5/1920 1920:F♯5/1920", page.Notes());
        Assert.Equal([1, 2], page.Read().Doubtful);
    }

    [Fact]
    public void An_accidental_of_the_first_chord_is_no_key()
    {
        // B flat and D flat: the first flat is set apart before the other, close after the clef.
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 42, 2);
        page.Glyph(MusicGlyph.AccidentalFlat, 60, 4);
        page.Glyph(MusicGlyph.AccidentalFlat, 65.5, 6);
        page.Note(71, up: true, [4, 6], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.RestHalf, 120, 4);
        page.Whole(200, 4);

        Assert.Equal("0:A♯4/960 0:C♯5/960 1920:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_new_key_at_a_systems_start_is_told_by_the_other_staff_or_by_the_warning_before_it(bool other)
    {
        // Two flats, then three, a space before the A flat the treble starts on.
        var page = new DrawnPage(right: 300, staves: other ? 2 : 1);
        for (int system = 0; system < 2; system++)
        {
            if (system > 0)
            {
                page.System();
            }

            page.BarLine(other ? 300 : 270);
            Key(page, 45, MusicGlyph.AccidentalFlat, system == 0 ? [4, 7] : [4, 7, 3]);
            page.Whole(system == 0 ? 90 : 64.5, 3);
            if (other)
            {
                foreach ((int index, int step) in new[] { 2, 5, 1 }.Take(2 + system).Index())
                {
                    page.Glyph(MusicGlyph.AccidentalFlat, 45 + (index * 5), step, staff: 1);
                }

                page.Whole(system == 0 ? 90 : 64.5, 4, staff: 1);
            }
            else if (system == 0)
            {
                Key(page, 275, MusicGlyph.AccidentalFlat, 4, 7, 3);
            }
        }

        Assert.Equal([-2, -3], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_last_bar_of_many_bars_rest_is_a_bar_though_its_number_is_printed_in_a_meters_digits()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(100, 160, 220, 280, 340, 400, 440);
        foreach (double x in new[] { 60.0, 120, 180, 240, 300, 360 })
        {
            page.Whole(x, 4);
        }

        page.Glyph(MusicGlyph.TimeSig8, 417, 12);

        Assert.Equal(7, page.Read().Bars);
    }

    [Fact]
    public void An_accidental_after_the_meter_is_no_key()
    {
        // A second, its upper note sharp and on the stem's far side.
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 42, 2);
        page.Glyph(MusicGlyph.TimeSig4, 50, 6);
        page.Glyph(MusicGlyph.TimeSig4, 50, 2);
        page.Glyph(MusicGlyph.AccidentalSharp, 62, 8);
        page.Note(69, up: true, [7]);
        page.Glyph(MusicGlyph.NoteheadBlack, 75, 8);
        page.Glyph(MusicGlyph.RestQuarter, 100, 4);
        page.Glyph(MusicGlyph.RestHalf, 130, 4);
        page.Whole(200, 8);

        Assert.Equal("0:E5/480 0:F♯5/480 1920:F5/1920", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_key_with_no_note_at_its_last_signs_height_is_sure_however_close_the_first_note()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        Key(page, 176, MusicGlyph.AccidentalSharp, 8, 5);
        page.Whole(189.5, 3);

        Assert.Equal([0, 2], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Empty(page.Read().Doubtful);
    }
}