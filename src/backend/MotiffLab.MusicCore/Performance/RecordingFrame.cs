using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Performance;

/// <summary>What the piece's Notes gave a recording (decision record 0037): the frame, or why there is none.</summary>
/// <param name="Grid">The bars and beats from the Notes, with how much matched and the transposition in its <see cref="BarGrid.Reference"/>; null when the Notes were not applied.</param>
/// <param name="RefusedAt">When the Notes were not applied, the share of the notes heard that matched them, in percent; null when they were.</param>
internal sealed record FrameFound(BarGrid? Grid, int? RefusedAt)
{
    /// <summary>The hand of each note heard that matched a note of the Notes, by its id: that note's, inferred from the Notes.</summary>
    public IReadOnlyDictionary<string, Attributed<Hand>> Hands { get; init; } = new Dictionary<string, Attributed<Hand>>(StringComparer.Ordinal);

    public bool Equals(FrameFound? other) =>
        other is not null && Equals(Grid, other.Grid) && RefusedAt == other.RefusedAt && Hands.Count == other.Hands.Count
        && Hands.All(pair => other.Hands.TryGetValue(pair.Key, out Attributed<Hand>? hand) && hand == pair.Value);

    public override int GetHashCode() => HashCode.Combine(Grid, RefusedAt, Hands.Count);

    /// <summary>Why the Notes were not applied, «Совпало 18 % нот — ноты записаны по записи»; null when they were.</summary>
    public string? Refusal(Words words) => RefusedAt is int percent
        ? words.T($"{percent} % of the notes matched the Notes: the notes are written from the recording", $"Совпало {percent} % нот — ноты записаны по записи")
        : null;
}

/// <summary>
/// The frame of a recording's notes taken from the piece's working Notes (decision record 0037, sections 2 and 3): the notes
/// heard aligned with the Notes (<see cref="PerformanceAlignment"/>), the 12 transpositions tried when they do not match as
/// written; from the anchors, a beat map that follows the playing between them, the Notes' bars with their numbers, pickup
/// and metre changes, and their key signatures; a stretch of more than <see cref="MostBarsOutside"/> bars without anchors
/// on its own grid (0016), «вне опоры»; bars the performer inserted numbered after the one before, «12а». The result is a
/// <see cref="BarGrid"/> like any other, holding where it came from (<see cref="BarGrid.Reference"/>), so applying it moves
/// no note in time and changes no pitch. With it (section 7, v1.8 з-4): each bar's rhythm in the Notes, the hand of each
/// note heard that matched one of the Notes, and the notes heard that are likely overtones. Below <see cref="LeastMatchedPercent"/> % matched the Notes are not applied.
/// Integer arithmetic, deterministic.
/// </summary>
internal static partial class RecordingFrame
{
    /// <summary>Fewer of the notes heard matching the Notes than this, in percent, and the Notes are not applied.</summary>
    public const int LeastMatchedPercent = 50;

    /// <summary>A stretch without anchors longer than this many bars is written on its own grid, «вне опоры».</summary>
    public const int MostBarsOutside = 2;

    /// <summary>Played this much faster than the typical tempo between two anchors, in thousandths, the performer skipped music there.</summary>
    private const long Skipped = 1600;

    /// <summary>The transpositions tried, nearest first, when the Notes as written match less than half of the notes heard.</summary>
    private static readonly int[] s_shifts = [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6];

    /// <summary>
    /// The notes heard written on the frame from <paramref name="notes"/>, marked transcribed, those that matched a note of the
    /// Notes in its hand, inferred from them; when the Notes are not applied,
    /// on the bars found from the playing (0016) with what the player entered.
    /// </summary>
    /// <param name="source">The Notes' name, for the line of honesty.</param>
    /// <param name="entered">
    /// The metre, tempo and pickup the player entered (case 2). Where anchors exist the beat follows the playing (a flat
    /// tempo there made Andrei's prototype «дикий»); the entered tempo is used for every stretch without anchors (Before,
    /// Between, Outside, After) instead of borrowing the neighbours' beat, and the entered meter and pickup lay the bars as now.
    /// </param>
    public static (FrameFound Found, ImportedPiece Piece) Heard(ImportedPiece heard, ImportedPiece notes, string source, GridHint? entered = null)
    {
        FrameFound found = Find(heard, notes, source, entered);
        if (found.Grid is { } grid)
        {
            ImportedPiece written = Transcribed.Mark(grid.Apply(heard));
            return (found, written with { Notes = [.. written.Notes.Select(note => found.Hands.TryGetValue(note.Id, out Attributed<Hand>? hand) ? note with { Hand = hand } : note)] });
        }

        TimeSignature? metre = entered?.Signature is { } asked && BarGrid.Signatures.Contains(asked) ? asked : null;
        var search = new GridSearch { Hint = entered is null ? null : entered with { Signature = null } };
        return (found, RecordingBars.Heard(heard, search, metre).Piece);
    }

    /// <summary>The frame from the Notes for the notes heard, or why there is none.</summary>
    /// <exception cref="ArgumentException">The piece heard was not imported from MIDI, which is what transcription writes.</exception>
    public static FrameFound Find(ImportedPiece heard, ImportedPiece notes, string source, GridHint? entered = null)
    {
        ArgumentNullException.ThrowIfNull(heard);
        ArgumentNullException.ThrowIfNull(notes);
        MidiImport midi = heard.Midi ?? throw new ArgumentException("A transcription is read as MIDI.", nameof(heard));
        var clock = new RecordingBars.Clock(midi.Tempos);
        PlayedNote[] played = [.. PlayedNotes.Of(midi).OrderBy(note => note.Onset).ThenBy(note => note.Pitch.MidiNumber)];
        if (played.Length == 0 || notes.Notes.Count == 0)
        {
            return new FrameFound(null, 0);
        }

        (int shift, Note[] printed, Anchor[] anchors) = Transposition(notes.Notes, played);
        List<Anchor[]> runs = Runs(anchors, printed, played, notes.Meter);
        Dictionary<int, Note?> groups = Groups(runs, printed, played);
        int percent = groups.Values.Count(same => same is not null) * 100 / played.Length;
        if (percent < LeastMatchedPercent || runs.Count == 0 || Lay(runs, notes, played, entered) is not { } laid)
        {
            return new FrameFound(null, percent);
        }

        var reference = new GridReference(source, [.. runs.SelectMany(run => run)], [.. laid.Bars.Select(bar => bar.Number)])
        {
            MatchedPercent = percent,
            Transposed = shift,
            Keys = shift == 0 ? laid.Keys : [],
            BarsEntered = laid.Entered,
            Places = [.. laid.Bars.Select(bar => bar.Printed is { } inNotes ? BeatPlaces.Of(inNotes, notes.Notes) : null)],
            Overtones = Overtones(groups, played),
        };
        return new FrameFound(laid.Grid(clock, reference), null) { Hands = Hands(groups, played) };
    }

    /// <summary>The notes heard in an anchored group that has no such pitch in the Notes which the comparison judges likely hearing errors, by id.</summary>
    private static string[] Overtones(Dictionary<int, Note?> groups, PlayedNote[] played) => [.. groups
        .Where(group => group.Value is null && PerformanceComparison.IsLikelyArtefact(played[group.Key], played))
        .Select(group => played[group.Key].Id)
        .Order(StringComparer.Ordinal)];

    /// <summary>The hand of each note heard that matched a note of the Notes with a hand, by id: that hand, inferred from the Notes.</summary>
    private static Dictionary<string, Attributed<Hand>> Hands(Dictionary<int, Note?> groups, PlayedNote[] played) => groups
        .Where(group => group.Value?.Hand is not null)
        .ToDictionary(group => played[group.Key].Id, group => new Attributed<Hand>(group.Value!.Hand!.Value, Attribution.Inferred(group.Value.Hand.Attribution.Confidence)), StringComparer.Ordinal);

    /// <summary>The Notes as written when they match at least half of the notes heard, else the transposition of them that matches most, nearest first.</summary>
    private static (int Shift, Note[] Printed, Anchor[] Anchors) Transposition(IReadOnlyList<Note> notes, PlayedNote[] played)
    {
        (int Shift, Note[] Printed, Anchor[] Anchors) best = (0, [], []);
        int most = -1;
        foreach (int shift in s_shifts)
        {
            Note[] printed = [.. notes
                .Where(note => note.Pitch.MidiNumber + shift is >= 0 and <= Pitch.MaxMidiNumber)
                .Select(note => shift == 0 ? note : note with { Pitch = new Pitch(note.Pitch.MidiNumber + shift) })];
            Anchor[] anchors = [.. PerformanceAlignment.Align(printed, played).Anchors];
            int matched = Matched([anchors], printed, played);
            if (matched > most)
            {
                most = matched;
                best = (shift, printed, anchors);
            }

            if (shift == 0 && matched * 100 >= LeastMatchedPercent * played.Length)
            {
                break;
            }
        }

        return best;
    }

    /// <summary>The notes heard that sound in an anchored group with a pitch the Notes have there.</summary>
    private static int Matched(IEnumerable<Anchor[]> runs, Note[] printed, PlayedNote[] played) =>
        Groups(runs, printed, played).Values.Count(same => same is not null);

    /// <summary>
    /// Each note heard that sounds in an anchored group, by its index in <paramref name="played"/>, with the note of the
    /// Notes of its pitch there; null when the Notes have no such pitch in any group it sounds in.
    /// </summary>
    private static Dictionary<int, Note?> Groups(IEnumerable<Anchor[]> runs, Note[] printed, PlayedNote[] played)
    {
        ILookup<long, Note> at = printed.ToLookup(note => note.Span.Onset.Value);
        long[] onsets = [.. played.Select(note => note.Onset)];
        var groups = new Dictionary<int, Note?>();
        foreach (Anchor anchor in runs.SelectMany(run => run))
        {
            int found = Array.BinarySearch(onsets, anchor.Microseconds);
            int i = found >= 0 ? found : ~found;
            while (i > 0 && onsets[i - 1] == anchor.Microseconds)
            {
                i--;
            }

            for (; i < played.Length && played[i].Onset <= anchor.Microseconds + PerformanceAlignment.GroupWindowMicroseconds; i++)
            {
                Note? same = at[anchor.Score.Value].FirstOrDefault(note => note.Pitch.MidiNumber == played[i].Pitch.MidiNumber);
                if (!groups.TryGetValue(i, out Note? had) || had is null)
                {
                    groups[i] = same;
                }
            }
        }

        return groups;
    }

    /// <summary>
    /// The anchors in runs that each follow the Notes forward, in the order played: the alignment split where more than
    /// <see cref="MostBarsOutside"/> bars pass without an anchor or the performer skips music, and each such stretch aligned
    /// again on its own against the Notes played before it, so a repeat the performer takes, a gap of the alignment, finds
    /// the music it plays again; what is played before the first run is not music played again.
    /// </summary>
    private static List<Anchor[]> Runs(Anchor[] anchors, Note[] printed, PlayedNote[] played, MeterMap meter)
    {
        if (anchors.Length < 2)
        {
            return [];
        }

        long perTick = TypicalPerTick(anchors);
        long bar = meter.BarAt(anchors[0].Score).Signature.BarTicks * perTick / 1000;
        long[] onsets = [.. played.Select(note => note.Onset)];
        List<Anchor[]> runs = Split(anchors, perTick, bar, onsets);
        var again = new List<Anchor[]>();
        long[] ends = [long.MinValue, .. runs.Select(run => run[^1].Microseconds)];
        long[] starts = [.. runs.Select(run => run[0].Microseconds), long.MaxValue];
        for (int k = 1; k < ends.Length; k++)
        {
            PlayedNote[] inside = [.. played.Where(note => note.Onset > ends[k] && note.Onset < starts[k])];
            if (inside.Length == 0 || inside[^1].Onset - inside[0].Onset <= MostBarsOutside * bar)
            {
                continue;
            }

            // Music played again goes back to what was played before: the Notes up to where the run before ended.
            Note[] before = [.. printed.Where(note => note.Span.Onset <= runs[k - 1][^1].Score)];
            Anchor[] found = [.. PerformanceAlignment.Align(before, inside).Anchors];
            if (found.Length > 1 && 100 * Matched([found], before, inside) >= LeastMatchedPercent * inside.Length)
            {
                again.AddRange(Split(found, perTick, bar, onsets));
            }
        }

        return [.. runs.Concat(again).Where(run => run.Length > 1).OrderBy(run => run[0].Microseconds)];
    }

    /// <summary>How long the onsets strictly between two times span: from the first to the last; 0 for none.</summary>
    private static long OnsetSpan(long[] onsets, long from, long to)
    {
        long[] inside = [.. onsets.Where(onset => onset > from && onset < to)];
        return inside.Length == 0 ? 0 : inside[^1] - inside[0];
    }

    /// <summary>The typical time a tick of the Notes takes between two anchors, in thousandths of a microsecond.</summary>
    private static long TypicalPerTick(Anchor[] anchors)
    {
        long[] rates = [.. anchors.Zip(anchors.Skip(1), (a, b) => (b.Microseconds - a.Microseconds) * 1000 / (b.Score.Value - a.Score.Value)).Order()];
        return Math.Max(1, rates[rates.Length / 2]);
    }

    /// <summary>
    /// The anchors split where more than <see cref="MostBarsOutside"/> bars of time pass without one, where the Notes go on
    /// <see cref="Skipped"/> times faster than played (music skipped), or where half a bar more than the Notes take passes
    /// with notes played over half a bar between (music inserted); a fermata or a pause, with nothing played, does not split.
    /// </summary>
    private static List<Anchor[]> Split(Anchor[] anchors, long perTick, long bar, long[] onsets)
    {
        var runs = new List<Anchor[]>();
        int from = 0;
        for (int i = 1; i <= anchors.Length; i++)
        {
            if (i < anchors.Length)
            {
                long played = anchors[i].Microseconds - anchors[i - 1].Microseconds;
                long expected = (anchors[i].Score.Value - anchors[i - 1].Score.Value) * perTick / 1000;
                bool inserted = 2 * (played - expected) >= bar && 2 * OnsetSpan(onsets, anchors[i - 1].Microseconds + PerformanceAlignment.GroupWindowMicroseconds, anchors[i].Microseconds) >= bar;
                if (played <= MostBarsOutside * bar && (expected < bar || expected * 1000 <= Skipped * played) && !inserted)
                {
                    continue;
                }
            }

            runs.Add(anchors[from..i]);
            from = i;
        }

        return runs;
    }
}