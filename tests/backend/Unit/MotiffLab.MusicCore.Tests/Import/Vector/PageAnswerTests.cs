using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>What the reader says of each page (#1133): read, with the bars to doubt, or not read and why.</summary>
public class PageAnswerTests
{
    private static DrawnPage FourBars()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 60.0, 160, 260, 360 })
        {
            page.Whole(x, 4);
        }

        return page;
    }

    [Fact]
    public void A_page_read_whole_has_nothing_to_doubt()
    {
        VectorPageReading read = FourBars().Read();

        Assert.Equal((VectorPageKind.Read, null, 4), (read.Kind, read.Reason, read.Bars));
        Assert.Empty(read.Doubtful);
    }

    [Fact]
    public void A_bar_with_a_sign_that_fits_no_note_is_doubtful()
    {
        DrawnPage page = FourBars();
        page.Glyph(MusicGlyph.AccidentalSharp, 210, 7);

        Assert.Equal([2], page.Read().Doubtful);
    }

    /// <summary>
    /// A font of Sibelius prints a double whole note where the notes ask for a half rest, as in the first bar of the waltz op. 69
    /// no. 1: in 3/4 it is the rest, and a guess. Where a bar is as long as one, it is the note.
    /// </summary>
    [Theory]
    [InlineData(3, "960:F4/240 1200:G4/240", true)]
    [InlineData(9, "0:C3/3840 0:F5/3840 3840:F4/240 4080:G4/240", false)]
    public void A_double_whole_note_longer_than_its_bar_is_a_half_rest(int beats, string notes, bool guessed)
    {
        var page = new DrawnPage(right: 300, staves: 2);
        for (int staff = 0; staff < 2; staff++)
        {
            page.Glyph(MusicGlyph.TimeSig0 + beats, 50, 6, staff);
            page.Glyph(MusicGlyph.TimeSig4, 50, 2, staff);
        }

        page.Glyph(MusicGlyph.NoteheadDoubleWhole, 80, 8);
        page.Glyph(MusicGlyph.NoteheadDoubleWhole, 80, 3, staff: 1);
        page.Beamed(150, 30, [1, 2]);
        page.Glyph(MusicGlyph.RestQuarter, 150, 4, staff: 1);
        page.BarLine(300);

        Assert.Equal(notes, page.Notes());
        Assert.Equal(guessed ? [1] : [], page.Read().Doubtful);
    }

    [Fact]
    public void A_bar_printed_longer_than_its_meter_is_doubtful()
    {
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 440);
        foreach (int staff in new[] { 0, 1 })
        {
            page.Whole(60, 4, staff);
            page.Whole(160, 4, staff);
            page.Note(260, up: true, [4], staff: staff);
        }

        Assert.Equal([2], page.Read().Doubtful);
    }

    [Fact]
    public void A_bar_where_a_staff_is_silent_with_no_rest_is_doubtful()
    {
        // The upper staff's second quarter stands with its first, so its third beat has nothing: the sums alone would not tell.
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 440);
        page.Whole(60, 4);
        page.Whole(60, 4, staff: 1);
        page.Quarters(160, 60, [2, 3, 4, 5], staff: 1);
        page.Note(160, up: true, [4]);
        page.Note(220, up: true, [4]);
        page.Note(340, up: true, [4]);

        Assert.Equal([2], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(63, 123, true)]
    [InlineData(64, 122, false)]
    public void A_curve_from_middle_to_middle_of_two_like_notes_is_a_tie_to_doubt(double left, double right, bool doubtful)
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(170, 300);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Curve(left, right, 0);
        page.Whole(200, 4);

        Assert.Equal("0:G4/1920 1920:B4/1920", page.Notes());
        Assert.Equal(doubtful ? [1] : [], page.Read().Doubtful);
    }

    [Fact]
    public void Heads_left_out_are_counted_whatever_heads_two_voices_share()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 45.0, 145, 245, 345 })
        {
            // The first head hangs on a stem of each voice.
            page.Quarters(x, 24, [2, 3, 4, 5]);
            page.Page.Vertical.Add(new Stroke(x, page.Y(2), x, page.Y(-5)));
        }

        page.Glyph(MusicGlyph.NoteheadBlack, 55, -4);
        page.Glyph(MusicGlyph.NoteheadBlack, 80, -4);

        Assert.Equal(VectorPageReason.Unsure, page.Read().Reason);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_staff_left_blank_is_as_printed_but_not_one_with_small_notes_alone(bool small)
    {
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 440);
        page.Whole(60, 4);
        page.Whole(60, 4, staff: 1);
        page.Quarters(160, 60, [2, 3, 4, 5], staff: 1);
        if (small)
        {
            page.Note(160, up: true, [4], size: 0.6);
        }

        Assert.Equal(small ? [2] : [], page.Read().Doubtful);
    }

    [Fact]
    public void A_pickup_where_a_staff_misses_a_beat_is_doubtful()
    {
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(240, 440);
        page.Quarters(60, 60, [2, 3, 4], staff: 1);
        page.Note(60, up: true, [4]);
        page.Note(180, up: true, [4]);
        page.Whole(260, 4);
        page.Whole(260, 4, staff: 1);

        Assert.Equal([1], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Small_notes_that_may_be_notes_in_time_keep_their_bar_doubtful(bool besideRest)
    {
        // A solo part's staff in small print, or a cue beside the player's rest: read as grace notes, they would be lost unseen.
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(300);
        page.Quarters(60, 60, [2, 3, 4, 5], staff: 1);
        double[] small = besideRest ? [60, 120] : [60, 120, 180, 240];
        foreach (double x in small)
        {
            page.Note(x, up: true, [5], size: 0.75);
        }

        if (besideRest)
        {
            page.Glyph(MusicGlyph.RestHalf, 90, 2);
            page.Quarters(180, 60, [4, 3]);
        }

        Assert.Equal([1], page.Read().Doubtful);
        Assert.NotEmpty(ScanCheck.Of(page.Piece()).Flagged);
    }

    [Theory]
    [InlineData(46, 24, true)]
    [InlineData(60, 24, true)]
    [InlineData(60, 8, true)]
    [InlineData(80, 24, true)]
    [InlineData(110, 15, true)]
    [InlineData(120, 10, true)]
    [InlineData(120, 6.2, false)]
    [InlineData(132, 11, false)]
    [InlineData(145, 8, false)]
    public void Small_notes_under_a_beam_are_a_cue_where_a_rest_stands_with_them_or_they_stand_as_notes_in_time_do(double first, double apart, bool doubtful)
    {
        // Close together, off the bass's notes and well after the rest, they are an ornament's notes, before the main one.
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(300);
        page.Quarters(60, 60, [2, 3, 4, 5], staff: 1);
        Stroke[] stems = [.. Enumerable.Range(0, 4).Select(index => page.Note(first + (index * apart), up: true, [5], size: 0.75))];
        page.Page.Quads.Add(new Quad(stems[0].X0, stems[^1].X0, stems[0].Y0 - 1, stems[0].Y0 + 1, stems[0].Y0 - 1, stems[0].Y0 + 1));
        page.Glyph(MusicGlyph.RestHalf, 60, 2);
        page.Quarters(180, 60, [4, 3]);

        Assert.Equal(doubtful ? [1] : [], page.Read().Doubtful);
        Assert.Equal(doubtful, ScanCheck.Of(page.Piece()).Flagged.Any());
    }

    [Theory]
    [InlineData(120, true)]
    [InlineData(109, false)]
    public void Two_small_notes_each_over_a_note_of_the_bass_are_a_cue(double first, bool doubtful)
    {
        // Two quavers of the bass 2.2 spaces apart; a pair that only ends over the first of them is an ornament.
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(300);
        page.Quarters(60, 60, [4]);
        page.Note(120, up: false, [4], MusicGlyph.NoteheadHalf);
        page.Quarters(240, 60, [4]);
        page.Quarters(60, 60, [2], staff: 1);
        page.Quarters(180, 60, [3, 4], staff: 1);
        foreach ((double x, int step, double size, int staff) in new[] { (first, 8, 0.75, 0), (120, 2, 1, 1) })
        {
            Stroke one = page.Note(x, up: true, [step], staff: staff, size: size), two = page.Note(x + 11, up: true, [step], staff: staff, size: size);
            page.Page.Quads.Add(new Quad(one.X0, two.X0, one.Y0 - 1, one.Y0 + 1, one.Y0 - 1, one.Y0 + 1));
        }

        Assert.Equal(doubtful ? [1] : [], page.Read().Doubtful);
    }

    [Fact]
    public void A_page_that_does_not_add_up_is_not_read_and_says_so()
    {
        DrawnPage page = FourBars();
        page.Note(90, up: true, [4]);
        page.Note(190, up: true, [4]);

        VectorPageReading read = page.Read();

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Unsure), (read.Kind, read.Reason));
        Assert.Null(read.MusicXml);
        Assert.Empty(read.Doubtful);
    }

    [Fact]
    public void A_page_in_an_unknown_font_or_with_uneven_systems_says_why()
    {
        var font = new DrawnPage(right: 300);
        font.Page.UnknownMusicGlyphs = 20;
        var uneven = new DrawnPage(right: 300, staves: 2);
        uneven.Whole(60, 4);
        uneven.Page.Horizontal.AddRange(Enumerable.Range(0, 5).Select(line => new Stroke(40, 400 + (5 * line), 300, 400 + (5 * line))));

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Font), (font.Read().Kind, font.Read().Reason));
        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Layout), (uneven.Read().Kind, uneven.Read().Reason));
    }

    [Fact]
    public void A_picture_is_a_scan_and_an_empty_page_has_no_music()
    {
        var picture = new VectorPage { Number = 1, Width = 595, Height = 842, Pictured = 1 };
        var empty = new VectorPage { Number = 2, Width = 595, Height = 842 };

        VectorPageReading scan = VectorReader.ReadPage(picture, new ReadingState()), blank = VectorReader.ReadPage(empty, new ReadingState());

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Image), (scan.Kind, scan.Reason));
        Assert.Equal((VectorPageKind.Blank, null), (blank.Kind, blank.Reason));
    }

    /// <summary>A logo on a title page and a figure among words are no scan, and neither is a lone sign of a music font.</summary>
    [Fact]
    public void A_page_with_a_picture_on_a_part_of_it_has_no_music()
    {
        var title = new VectorPage { Number = 1, Width = 595, Height = 842, Pictured = 0.4, MusicGlyphs = 1 };
        title.Glyphs.Add(new PlacedGlyph(MusicGlyph.AccidentalSharp, 100, 100, 20, 105));

        VectorPageReading read = VectorReader.ReadPage(title, new ReadingState());

        Assert.Equal((VectorPageKind.Blank, null), (read.Kind, read.Reason));
    }

    /// <summary>Notes to be checked bar by bar are no notes read; three such bars on a short last page are.</summary>
    [Theory]
    [InlineData(4, 4, false)]
    [InlineData(8, 4, true)]
    [InlineData(3, 3, true)]
    public void A_page_with_more_than_half_of_its_bars_in_doubt_is_not_read(int bars, int doubtful, bool isRead)
    {
        var page = new DrawnPage(right: 40 + (100 * bars));
        for (int bar = 0; bar < bars; bar++)
        {
            page.BarLine(140 + (100 * bar));
            page.Whole(60 + (100 * bar), 4);
            if (bar < doubtful)
            {
                page.Glyph(MusicGlyph.AccidentalSharp, 110 + (100 * bar), 7);
            }
        }

        VectorPageReading read = page.Read();

        Assert.Equal(isRead ? (VectorPageKind.Read, null, doubtful) : (VectorPageKind.Scan, VectorPageReason.Unsure, 0), (read.Kind, read.Reason, read.Doubtful.Count));
    }

    [Fact]
    public void A_grace_note_read_from_print_is_no_reason_to_doubt_the_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        Stroke stem = page.Note(52, up: true, [5], size: 0.6);
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thUp, stem.X0, stem.Y0, 12, stem.X0 + 3));
        page.Quarters(80, 45, [4, 3, 2, 1]);

        ScanCheck check = ScanCheck.Of(page.Piece());

        Assert.NotEmpty(page.Piece().MusicXml!.GraceNotes);
        Assert.Empty(check.Flagged);
    }
}