using System.Text.Json;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>A beat of the print as played: when it fell in the recording, its bar, its place in the bar and its length in canonical ticks.</summary>
/// <param name="Bar">The print's bar number (0 for a pickup); a repeat plays a number again.</param>
/// <param name="Ordinal">The bar counted in the order played, the way a recording's bars are written: from 0 after a pickup, else from 1.</param>
/// <param name="Length">Seconds to the next beat, or to the end.</param>
internal sealed record TruthBeat(double Seconds, int Bar, int Index, int Unit, int Ordinal, double Length);

/// <summary>
/// A deliberate deviation from the print: "changedChord", "inserted" and "ornament" are a note played at <see cref="At"/>
/// that the print does not have; "evenDotted" a dotted pair played even, its second note at <see cref="At"/> and its
/// first at <see cref="FirstAt"/>; "intro" free playing from <see cref="From"/> to <see cref="To"/>; "jump" a repeat
/// skipped or taken.
/// </summary>
internal sealed record TruthDeviation(string Kind, double At, int Pitch, double From, double To, double FirstAt, double DottedQuarters, double EvenQuarters);

/// <summary>
/// What was played in a recording measured by <see cref="RecordingMeasure"/> (v1.8 з-1): when every beat of the print
/// fell, in seconds of the recording, and the performer's deliberate deviations. A reference recording's truth is exact
/// (<c>Fixtures/*.truth.json</c>); a real recording's comes from a bar map, print bar to second (<see cref="FromBarMap"/>).
/// </summary>
internal sealed record RecordingTruth(string Case, IReadOnlyList<TruthBeat> Beats, double End, IReadOnlyList<TruthDeviation> Deviations)
{
    /// <summary>The truth file of a reference recording: beats as [seconds, bar, index, unit], the end and the deviations.</summary>
    public static RecordingTruth Read(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        JsonElement root = document.RootElement;
        (double, int, int, int)[] beats = [.. root.GetProperty("beats").EnumerateArray()
            .Select(beat => (beat[0].GetDouble(), beat[1].GetInt32(), beat[2].GetInt32(), beat[3].GetInt32()))];
        TruthDeviation[] deviations = [.. root.GetProperty("deviations").EnumerateArray().Select(Deviation)];
        double end = root.GetProperty("end").GetDouble();
        return new RecordingTruth(root.GetProperty("case").GetString()!, Ordinals(beats, end), end, deviations);
    }

    /// <summary>
    /// The truth of a recording from a bar map (the November prototype's <c>*-bars.json</c>: each print bar's length in
    /// quarters and the second it starts): every bar split into equal quarters, a short first bar taken as a pickup, the
    /// last bar as long as the one before, a bar the map gives no time left out.
    /// </summary>
    public static RecordingTruth FromBarMap(string name, string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        (double Length, double Start)[] bars = [.. document.RootElement.EnumerateArray()
            .Select(bar => (bar.GetProperty("length").GetDouble(), bar.GetProperty("t").GetDouble()))];
        bool pickup = bars.Length > 1 && bars[0].Length < bars[1].Length;
        var beats = new List<(double, int, int, int)>();
        for (int i = 0; i < bars.Length; i++)
        {
            double end = i + 1 < bars.Length ? bars[i + 1].Start : bars[i].Start + (bars[i].Start - bars[i - 1].Start);
            if (end <= bars[i].Start)
            {
                // The map found no time for this bar (the alignment failed there): it is left out.
                continue;
            }

            int count = (int)Math.Round(bars[i].Length);
            for (int k = 0; k < count; k++)
            {
                beats.Add((bars[i].Start + ((end - bars[i].Start) * k / count), pickup ? i : i + 1, k, 480));
            }
        }

        double last = bars[^1].Start + (bars[^1].Start - bars[^2].Start);
        return new RecordingTruth(name, Ordinals(beats, last), last, []);
    }

    /// <summary>The downbeats of whole bars: the first beat of every bar but a pickup.</summary>
    public IEnumerable<TruthBeat> Downbeats => Beats.Where(beat => beat.Index == 0 && beat.Ordinal > 0);

    /// <summary>How many bars were played, a pickup counted.</summary>
    public int Bars => Beats.Select(beat => beat.Ordinal).Distinct().Count();

    /// <summary>The pickup's length in canonical ticks; 0 without one.</summary>
    public long Pickup => Beats.Where(beat => beat.Ordinal == 0).Sum(beat => (long)beat.Unit);

    /// <summary>A played bar's length in canonical ticks.</summary>
    public long BarTicks(int ordinal) => Beats.Where(beat => beat.Ordinal == ordinal).Sum(beat => (long)beat.Unit);

    /// <summary>Whether <paramref name="seconds"/> is free playing outside the print (an intro), or before or after it.</summary>
    public bool Outside(double seconds) =>
        seconds < Beats[0].Seconds - 0.05 || seconds >= End || Deviations.Any(deviation => deviation.Kind == "intro" && seconds >= deviation.From && seconds < deviation.To);

    private static TruthBeat[] Ordinals(IReadOnlyList<(double Seconds, int Bar, int Index, int Unit)> beats, double end)
    {
        var numbered = new TruthBeat[beats.Count];
        int ordinal = beats[0].Bar == 0 ? 0 : 1;
        for (int i = 0; i < beats.Count; i++)
        {
            if (i > 0 && beats[i].Index == 0)
            {
                ordinal++;
            }

            double next = i + 1 < beats.Count ? beats[i + 1].Seconds : end;
            numbered[i] = new TruthBeat(beats[i].Seconds, beats[i].Bar, beats[i].Index, beats[i].Unit, ordinal, next - beats[i].Seconds);
        }

        return numbered;
    }

    private static TruthDeviation Deviation(JsonElement deviation)
    {
        double Number(string name) => deviation.TryGetProperty(name, out JsonElement value) ? value.GetDouble() : 0;
        return new TruthDeviation(deviation.GetProperty("kind").GetString()!, Number("at"), (int)Number("pitch"), Number("from"), Number("to"),
            Number("firstAt"), Number("dottedQuarters"), Number("evenQuarters"));
    }
}