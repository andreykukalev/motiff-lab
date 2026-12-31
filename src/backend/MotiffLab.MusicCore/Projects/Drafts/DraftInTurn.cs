using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>How what is written and a try take turns (instruction of 29 December, part 3, «Сравнить»).</summary>
internal enum TurnsBy
{
    /// <summary>«Целиком»: the whole place as written, then the whole try.</summary>
    Whole,

    /// <summary>«Такт за тактом»: a bar as written, then the same bar of the try, then the next one; only over the same bars.</summary>
    Bars,
}

/// <summary>One turn: the row that sounds, its own ticks, and where they start in the music in turn.</summary>
internal readonly record struct DraftTurn(string Row, TickSpan Span, Tick At);

/// <summary>
/// What is written and one try of a place heard in turn (build 1.37, #1145): both rows cut into turns and laid one after
/// another as one score, so it is played, repeated and counted as any piece is. Each turn has the tempo its row has there; a
/// note held out of a turn ends with it, and one held into a turn is struck at its start, as a passage started there plays it.
/// </summary>
internal sealed record DraftInTurn(SourceMusic Music, IReadOnlyList<DraftTurn> Turns)
{
    /// <exception cref="InvalidOperationException">Bar by bar over other bars than are written.</exception>
    public static DraftInTurn Of((string Row, SourceMusic Music) written, (string Row, SourceMusic Music) made, TurnsBy by, Words words)
    {
        if (by == TurnsBy.Bars && !TryFit.SameBars(written.Music, made.Music))
        {
            throw new InvalidOperationException(words.T(
                "Bar by bar needs the same bars in the same meter in both rows.",
                "Такт за тактом можно, только когда у обеих строк те же такты в том же размере."));
        }

        TickSpan[] bars = [.. written.Music.Bars.Select(static bar => bar.Span)];
        (string Row, SourceMusic Music, TickSpan Span)[] turns = by == TurnsBy.Bars
            ? [.. bars.SelectMany(bar => new[] { (written.Row, written.Music, bar), (made.Row, made.Music, bar) })]
            : [(written.Row, written.Music, Whole(written.Music)), (made.Row, made.Music, Whole(made.Music))];
        long at = 0;
        List<DraftTurn> laid = [];
        foreach ((string row, _, TickSpan span) in turns)
        {
            laid.Add(new DraftTurn(row, span, new Tick(at)));
            at += span.Duration;
        }

        return new DraftInTurn(DraftMusic.Joined([.. turns.Select(static (turn, index) => DraftFragment.Cut(turn.Music, turn.Span, Heard(turn.Music, turn.Span, index)))]), laid);
    }

    private static TickSpan Whole(SourceMusic music) => TickSpan.FromBounds(Tick.Zero, music.End);

    /// <summary>What sounds in a turn, within it; the rows share their notes' ids, so each turn has its own.</summary>
    private static IEnumerable<Note> Heard(SourceMusic music, TickSpan span, int turn) => music.Notes
        .Where(note => note.Span.Overlaps(span))
        .Select(note => note with
        {
            Id = $"t{turn}_{note.Id}",
            Span = TickSpan.FromBounds(note.Span.Onset < span.Onset ? span.Onset : note.Span.Onset, note.Span.End > span.End ? span.End : note.Span.End),
        });
}