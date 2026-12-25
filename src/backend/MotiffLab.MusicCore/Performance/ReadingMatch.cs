using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Performance;

/// <summary>
/// Two readings of the same music matched («Как напечатано», step 2; concept 3.3, point 1): the notes that start together
/// aligned with gaps as a performance is (<see cref="PerformanceAlignment.AlignOnsets"/>, ticks on both sides), which gives
/// each onset and each bar of the earlier reading its place in the later. The one match of two readings: the corrections
/// carried over (<see cref="ReadingCarry"/>) and the player's work in ticks following other working notes (the project's
/// FollowedWork) both read it. What is carried, and how it is told, belongs to them, not here. Pure: the same readings give
/// the same match.
/// </summary>
internal sealed class ReadingMatch
{
    private readonly ImportedPiece _before;
    private readonly ImportedPiece _after;
    private readonly IReadOnlyList<(long From, long To)> _onsets;
    private Dictionary<int, Bar>? _bars;

    public ReadingMatch(ImportedPiece before, ImportedPiece after)
    {
        ArgumentNullException.ThrowIfNull(before);
        ArgumentNullException.ThrowIfNull(after);
        _before = before;
        _after = after;
        // The one with fewer notes is laid in the other as early as it fits, so a few bars are found together, not note by note further on.
        _onsets = before.Notes.Count <= after.Notes.Count
            ? PerformanceAlignment.AlignOnsets(before.Notes, after.Notes)
            : [.. PerformanceAlignment.AlignOnsets(after.Notes, before.Notes).Select(static pair => (pair.To, pair.From))];
    }

    /// <summary>How far an onset of the earlier reading lies in the later: as far as the onsets matched at or before it, else the first matched.</summary>
    public long Shift(long onset)
    {
        (long From, long To)? at = _onsets.Count > 0 ? _onsets[0] : null;
        foreach ((long From, long To) pair in _onsets.TakeWhile(pair => pair.From <= onset))
        {
            at = pair;
        }

        return at is { } matched ? matched.To - matched.From : 0;
    }

    /// <summary>
    /// The bar of the later reading an earlier bar's music went to, moved as far as most of its onsets matched (the first of
    /// as many), when it starts a bar there; else null.
    /// </summary>
    public Bar? Moved(Bar earlier)
    {
        long start = earlier.Span.Onset.Value;
        long at = Math.Max(0, start + (_onsets.Where(pair => earlier.Span.Contains(new Tick(pair.From))).GroupBy(static pair => pair.To - pair.From)
            .MaxBy(static same => same.Count())?.Key ?? Shift(start)));
        Bar later = _after.Meter.BarAt(new Tick(at));
        return later.Span.Onset.Value == at ? later : null;
    }

    /// <summary>
    /// Where a place of the earlier reading lies in the later, by bars (Andrei's answer 5 of 2026-11-25: «по сопоставлению
    /// тактов»): in a bar with a match (<see cref="MatchedBars"/>), as far from the start of the bar its music moved to as it
    /// was from its own, at most to that bar's end; with <paramref name="end"/>, the end of a span, read in the bar it ends in.
    /// A place in a bar with no match is kept where the music before it went (<see cref="Shift"/>, as a correction is placed),
    /// and is not <c>Matched</c>.
    /// </summary>
    public (Tick At, bool Matched) Place(Tick at, bool end)
    {
        long from = end && at.Value > 0 ? at.Value - 1 : at.Value;
        Bar earlier = _before.Meter.BarAt(new Tick(from));
        _bars ??= MatchedBars();
        return _bars.TryGetValue(earlier.Number, out Bar later)
            ? (new Tick(later.Span.Onset.Value + Math.Min(at.Value - earlier.Span.Onset.Value, later.Span.Duration)), true)
            : (new Tick(Math.Max(0, at.Value + Shift(from))), false);
    }

    /// <summary>
    /// A span of the earlier reading in the later, its onset and its end each placed (<see cref="Place(Tick, bool)"/>); one
    /// that comes out empty or turned round keeps its length from its new onset. <c>Matched</c> when both ends are.
    /// </summary>
    public (TickSpan Span, bool Matched) Place(TickSpan span)
    {
        (Tick onset, bool first) = Place(span.Onset, end: false);
        (Tick end, bool last) = Place(span.End, end: true);
        return (end > onset ? TickSpan.FromBounds(onset, end) : new TickSpan(onset, span.Duration), first && last);
    }

    /// <summary>The bar of the later reading that stands in the place of an earlier one (<see cref="MatchedBars"/>), and whether the two hold the same music; null for a bar with no match.</summary>
    public (Bar Later, bool SameMusic)? Matched(Bar earlier)
    {
        _bars ??= MatchedBars();
        return _bars.TryGetValue(earlier.Number, out Bar later) ? (later, SameMusic(earlier, later)) : null;
    }

    /// <summary>
    /// Where the music of a span of the earlier reading lies in the later: from the first of its bars that is there to the
    /// last, so a bar the later reading has not takes nothing there; null when it has none of them. A bar is there when its
    /// match (<see cref="MatchedBars"/>) is the same music (<see cref="SameMusic"/>), not only a bar that stands in its place.
    /// </summary>
    public HeardPlace? Music(TickSpan span)
    {
        _bars ??= MatchedBars();
        Bar[] bars = [.. _bars.Keys.Order().Select(_before.Meter.GetBar).Where(bar => bar.Span.Overlaps(span) && SameMusic(bar, _bars[bar.Number]))];
        if (bars.Length == 0)
        {
            return null;
        }

        Tick onset = Place(bars[0].Span.Onset > span.Onset ? bars[0].Span.Onset : span.Onset, end: false).At;
        Tick end = Place(bars[^1].Span.End < span.End ? bars[^1].Span.End : span.End, end: true).At;
        return end > onset ? new HeardPlace(TickSpan.FromBounds(onset, end), bars[0].Span.Onset <= span.Onset, bars[^1].Span.End >= span.End) : null;
    }

    /// <summary>
    /// Whether two matched bars hold the same music: of the onsets of the one with fewer, more than half are the other's at
    /// the same place, as in a bar read badly, or three quarters wherever they stand (<see cref="Shared"/>). A silent bar's
    /// music is a silent bar.
    /// </summary>
    private bool SameMusic(Bar earlier, Bar later)
    {
        int before = Onsets(_before, earlier).Count, after = Onsets(_after, later).Count;
        (int inPlace, int matched) = Shared(earlier, later);
        int fewer = Math.Min(before, after);
        return fewer == 0 ? before == after : 2 * inPlace > fewer || 4 * matched >= 3 * fewer;
    }

    /// <summary>How many onsets of two bars sound alike: those at the same place of their bars, and those matched wherever they stand, as a recording's may.</summary>
    private (int InPlace, int Matched) Shared(Bar earlier, Bar later)
    {
        Dictionary<long, int[]> before = Onsets(_before, earlier), after = Onsets(_after, later);
        long on = later.Span.Onset.Value - earlier.Span.Onset.Value;
        bool Alike(long from, long to) => before.TryGetValue(from, out int[]? one) && after.TryGetValue(to, out int[]? other)
            && PerformanceAlignment.Similarity(one, other) >= PerformanceAlignment.AnchorSimilarity;
        return (before.Keys.Count(from => Alike(from, from + on)), _onsets.Count(pair => Alike(pair.From, pair.To)));
    }

    /// <summary>The pitches that start together in a bar, by their tick.</summary>
    private static Dictionary<long, int[]> Onsets(ImportedPiece reading, Bar bar) => reading.Notes.Where(note => bar.Span.Contains(note.Span.Onset))
        .GroupBy(static note => note.Span.Onset.Value).ToDictionary(static group => group.Key, static group => group.Select(static note => note.Pitch.MidiNumber).Distinct().ToArray());

    /// <summary>
    /// The earlier reading's bars with a match, by number, each with the bar of the later reading its music moved to
    /// (<see cref="Moved"/>) before the later reading's end, of several moved to one the bar with the most onsets of the two alike (<see cref="Shared"/>). A
    /// bar none of whose onsets matched (no notes, or none the alignment paired) moves as the music before it, and only to a
    /// bar no bar with matched onsets of its own moved to, before those of the bars after it: so the bars of a page the later
    /// reading has not are without a match rather than on the music after them or past it.
    /// </summary>
    private Dictionary<int, Bar> MatchedBars()
    {
        List<(int Number, Bar Later, (int InPlace, int Matched) Own)> moved = [];
        for (int number = _before.Meter.FirstBarNumber; ; number++)
        {
            Bar earlier = _before.Meter.GetBar(number);
            if (earlier.Span.Onset >= _before.End)
            {
                break;
            }

            if (Moved(earlier) is { } later && later.Span.Onset < _after.End)
            {
                moved.Add((number, later, Shared(earlier, later)));
            }
        }

        (int Number, Bar Later, (int InPlace, int Matched) Own)[] owned = [.. moved.Where(static bar => bar.Own != default).GroupBy(static bar => bar.Later.Number).Select(static same => same.MaxBy(static bar => bar.Own))];
        return moved.Where(bar => bar.Own != default ? owned.Contains(bar) : owned.All(own => own.Number < bar.Number ? own.Later.Number < bar.Later.Number : own.Later.Number > bar.Later.Number)).ToDictionary(static bar => bar.Number, static bar => bar.Later);
    }
}