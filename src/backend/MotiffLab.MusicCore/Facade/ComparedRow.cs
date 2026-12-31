using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>One of two compared places written as a row: its music from 0 in the key it is shown in, and its bars under those of the other.</summary>
/// <param name="From">Where in the piece the row begins.</param>
internal sealed record ComparedRow(Tick From, SourceMusic Music, NotationRow Notation, Func<Note, SpelledPitch> Names)
{
    /// <summary>How the row writes a note of the piece.</summary>
    public SpelledPitch Spelled(Note note) => Names(Music.Notes.First(own => own.Id == note.Id));

    /// <summary>Both rows, the piece shown <paramref name="semitones"/> higher, the second place moved to the first's key where the comparison moved it.</summary>
    public static ComparedRow[] Of(OpenPiece piece, PlaceComparison compared, int semitones)
    {
        (TickSpan[] first, TickSpan[] second) = Laid(piece.Notes, compared);
        return [Of(piece, [.. compared.Bars.Select(static bar => bar.First).OfType<PlaceBar>()], first, semitones), Of(piece, [.. compared.Bars.Select(static bar => bar.Second).OfType<PlaceBar>()], second, semitones - compared.Semitones)];
    }

    private static ComparedRow Of(OpenPiece piece, PlaceBar[] bars, TickSpan[] at, int semitones)
    {
        var span = TickSpan.FromBounds(bars[0].Span.Onset, bars[^1].Span.End);
        var whole = SourceMusic.OfPiece(piece.Piece, piece.Notes);
        SourceMusic music = DraftFragment.Cut(whole, span, whole.NotesIn(span.Onset, span.End));
        KeyChange[] stated = [.. piece.InKey(0).Written];
        KeyChange[] keys = [.. stated.Where(key => key.At <= span.Onset).TakeLast(1).Concat(stated.Where(key => key.At > span.Onset && key.At < span.End))
            .Select(key => new KeyChange(new Tick(Math.Max(0, key.At.Value - span.Onset.Value)), key.Fifths))];
        TransposedPiece? moved = semitones == 0 ? null : Transposition.By(music.Notes, keys, semitones);
        (music, keys) = moved is null ? (music, keys) : (music with { Notes = moved.Notes }, [.. moved.Keys]);
        RowBar[] row = [.. bars.Select((bar, index) => new RowBar(piece.Piece.Meter.SignatureAt(bar.Span.Onset), bar.Span.Duration, at[index]))];
        // The score's clefs were chosen for its own notes, not for those moved.
        PrintedNotation? clefs = moved is null ? PrintedNotation.ClefsOf(piece.Piece, span, []) : null;
        return new(span.Onset, music, WrittenRows.Of(music, keys, row, moved?.Spelling, clefs), PianoRollData.Spelled(keys, moved?.Spelling));
    }

    /// <summary>Where each bar of the rows stands in the time both share: bars in a pair by their beats, in other meters only the first notes together.</summary>
    private static (TickSpan[] First, TickSpan[] Second) Laid(IReadOnlyList<Note> notes, PlaceComparison compared)
    {
        PlaceBar[] one = [.. compared.Bars.Select(static bar => bar.First).OfType<PlaceBar>()], other = [.. compared.Bars.Select(static bar => bar.Second).OfType<PlaceBar>()];
        if (compared.Are == PlacesAre.OtherMeter)
        {
            (long before, long after) = (UpToFirstNote(notes, one), UpToFirstNote(notes, other));
            return (InTurn(one, Math.Max(0, after - before)), InTurn(other, Math.Max(0, before - after)));
        }

        List<TickSpan> first = [], second = [];
        long from = 0;
        foreach (ComparedBar pair in compared.Bars)
        {
            long starts = Math.Min(pair.First?.At ?? long.MaxValue, pair.Second?.At ?? long.MaxValue), ends = from;
            foreach ((PlaceBar? bar, List<TickSpan> row) in new[] { (pair.First, first), (pair.Second, second) })
            {
                if (bar is { } own)
                {
                    row.Add(new TickSpan(new Tick(from + own.At - starts), own.Span.Duration));
                    ends = Math.Max(ends, row[^1].End.Value);
                }
            }

            from = ends;
        }

        return ([.. first], [.. second]);
    }

    private static long UpToFirstNote(IReadOnlyList<Note> notes, PlaceBar[] bars) =>
        notes.Where(note => note.Span.Onset >= bars[0].Span.Onset && note.Span.Onset < bars[^1].Span.End).Select(note => note.Span.Onset.Value - bars[0].Span.Onset.Value).DefaultIfEmpty().Min();

    private static TickSpan[] InTurn(PlaceBar[] bars, long late) => [.. bars.Select(bar => new TickSpan(new Tick(bar.Span.Onset.Value - bars[0].Span.Onset.Value + late), bar.Span.Duration))];
}