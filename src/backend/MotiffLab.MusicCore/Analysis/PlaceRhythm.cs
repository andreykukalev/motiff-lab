using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// A rhythmic pattern of a place: the bars that go by it, in order, their numbers in words ("bars 1, 3, 5–8"), the
/// places of those bars, and the pattern as note signs (<paramref name="Figure"/>, "♩ ♪ ♪ ♪ ♪") with the same in words
/// for a screen reader; both null where a length of it is no single note value.
/// </summary>
internal sealed record RhythmPattern(int[] Bars, string Label, IReadOnlyList<TickSpan> Places, string? Figure, string? Spoken);

/// <summary>
/// How the rhythm of a place is made (brief 4.6.9; canvas B-45): the patterns its bars go by, only where one of them
/// repeats, and its syncopations, each with its label as the screen writes it and the same in words (<see cref="BarText"/>).
/// Nothing is counted or graded, and a place with neither has neither: the app then says
/// there are no syncopations. <paramref name="Inferred"/> where the notes are off the grid of note values (a performance), so the rhythm
/// is a reading of them. Read from the same measures as the rhythm facts (<see cref="BarRhythm"/>, the syncopations of
/// <see cref="MotifAnalyzer"/>).
/// </summary>
internal sealed record PlaceRhythm(IReadOnlyList<RhythmPattern> Patterns, IReadOnlyList<(FactPlace Place, string Spoken)> Syncopations, bool Inferred)
{
    private static readonly (long Ticks, string Note, string Pause)[] s_signs =
    [
        (1920, "𝅝", "𝄻"), (1440, "𝅗𝅥.", "𝄼."), (960, "𝅗𝅥", "𝄼"), (720, "♩.", "𝄽."), (480, "♩", "𝄽"),
        (360, "♪.", "𝄾."), (240, "♪", "𝄾"), (180, "𝅘𝅥𝅯.", "𝄿."), (120, "𝅘𝅥𝅯", "𝄿"),
    ];

    /// <summary>The place's patterns and syncopations; pure, as every measure of the analysis.</summary>
    public static PlaceRhythm Of(IEnumerable<Note> notes, MeterMap meter, MotifSelection selection, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(selection);
        Note[] chosen = MotifAnalyzer.Chosen(notes, selection);
        BarRhythm[] rhythms = BarRhythm.In([.. chosen.Select(note => note.Span.Onset).Distinct().Order()], meter, selection.Span);
        RhythmPattern[] patterns = rhythms.Any(rhythm => rhythm.Bars.Length > 1)
            ? [.. rhythms.Select(rhythm => Pattern(rhythm, meter, words))]
            : [];
        return new PlaceRhythm(patterns, MotifAnalyzer.SyncopationPlaces(chosen, meter, words), MotifAnalyzer.OffGridCount(chosen, meter) > 0);
    }

    private static RhythmPattern Pattern(BarRhythm rhythm, MeterMap meter, Words w)
    {
        long[] onsets = rhythm.Onsets;
        long[] lengths = [.. onsets.Select((onset, i) => (i + 1 < onsets.Length ? onsets[i + 1] : rhythm.Length) - onset)];
        (string Note, string Pause)?[] signs = [.. lengths.Prepend(onsets[0]).Select(Sign)];
        bool written = signs.Skip(1).All(sign => sign is not null) && (onsets[0] == 0 || signs[0] is not null);
        string? figure = written
            ? string.Join(" ", signs.Skip(1).Select(sign => sign!.Value.Note).Prepend(onsets[0] == 0 ? "" : signs[0]!.Value.Pause)).TrimStart()
            : null;
        string? spoken = written
            ? string.Join("–", lengths.Select(ticks => MotifAnalyzer.ValueName(ticks, w)).Prepend(onsets[0] == 0 ? "" : w.Say("analysis.rhythm.rest", ("valueName", MotifAnalyzer.ValueName(onsets[0], w))))).TrimStart('–')
            : null;
        return new RhythmPattern(rhythm.Bars, BarsLabel(rhythm.Bars, w), [.. rhythm.Bars.Select(bar => meter.GetBar(bar).Span)], figure, spoken);
    }

    private static (string Note, string Pause)? Sign(long ticks)
    {
        int index = Array.FindIndex(s_signs, sign => sign.Ticks == ticks);
        return index < 0 ? null : (s_signs[index].Note, s_signs[index].Pause);
    }

    /// <summary>"bar 2", "bars 1, 3, 5–8"; «такт 2», «такты 1, 3, 5–8»: runs of bars in a row written as a range.</summary>
    private static string BarsLabel(int[] bars, Words w)
    {
        var runs = new List<string>();
        for (int i = 0; i < bars.Length; i++)
        {
            int from = i;
            while (i + 1 < bars.Length && bars[i + 1] == bars[i] + 1)
            {
                i++;
            }

            string first = bars[from].ToString(CultureInfo.InvariantCulture);
            runs.Add(i - from >= 2 ? $"{first}–{bars[i].ToString(CultureInfo.InvariantCulture)}" : i > from ? $"{first}, {bars[i].ToString(CultureInfo.InvariantCulture)}" : first);
        }

        return w.Say("analysis.placeRhythm.bars", ("barsCount", bars.Length), ("runs", string.Join(", ", runs)));
    }
}