using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// How a sentence that a screen of version 2.0 shows writes a bar's address (kit «Полка», «Такты числами»; Andrei,
/// 22.12.2026), the one place of music-core that does. On the screen numerals alone, the same in both languages: a bar
/// «8.», bars «5–8», from a pickup «0.3–4» with the beat the pickup starts on, several «1., 3., 5–8», a position «6.2».
/// For a screen reader the words the sentences always had («такт 8», «такты 5–8», «такт 6 доля 2»), since a synthesiser
/// reads «6.2» as a fraction. A sentence is built once with each and answered as its text and its "spoken"; the iPad
/// writes its own texts by the same rule (BarBeat.swift). Every other sentence names its bars by <see cref="Words"/>
/// alone (<c>Words.Bars</c>).
/// </summary>
/// <param name="Words">The language of the sentence, and the words of a spoken address.</param>
/// <param name="Numerals">Whether the address is written for the screen.</param>
/// <param name="PickupBeat">The beat the piece's pickup starts on, counted as in its full bar; null with no pickup.</param>
internal readonly record struct BarText(Words Words, bool Numerals, int? PickupBeat = null)
{
    /// <summary>The address in words, for a screen reader.</summary>
    public static BarText Spoken(Words words) => new(words, false);

    /// <summary>The address in numerals, for the screen, in a piece of this <paramref name="meter"/>.</summary>
    public static BarText OnScreen(Words words, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(meter);
        return new(words, true, meter.HasPickup ? meter.ToPosition(Tick.Zero).Beat : null);
    }

    /// <summary>«3., 5–6 и ещё 2»; "bars 3, 5–6 and 2 more", «такт 3»: the bars in runs, in order, the list cut after <paramref name="max"/> runs.</summary>
    public string Bars(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals
            ? Words.Listed([.. Words.Runs(inOrder).Select(Run)], max, ", ", " ")
            : Words.Bars(Words.BarRuns(inOrder, max), inOrder.Length == 1);
    }

    /// <summary>«в 3., 5–6»; "in bars 3 and 5–6", «в такте 3»: <see cref="Bars"/> after «в».</summary>
    public string In(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals ? $"{Words.T("in", "в")} {Bars(inOrder, max)}" : Words.InBars(Words.BarRuns(inOrder, max), inOrder.Length == 1);
    }

    /// <summary>«2.1», off the beat «после 2.1»; "bar 2 beat 1", "bar 2 after beat 1": a position by its beat.</summary>
    public string At(MetricPosition position) => (Numerals, position.BeatOffset == 0) switch
    {
        (true, true) => Beat(position.Bar, position.Beat),
        (true, false) => $"{Words.T("after", "после")} {Beat(position.Bar, position.Beat)}",
        (false, true) => Words.T($"bar {position.Bar} beat {position.Beat}", $"такт {position.Bar} доля {position.Beat}"),
        (false, false) => Words.T($"bar {position.Bar} after beat {position.Beat}", $"такт {position.Bar} после доли {position.Beat}"),
    };

    /// <summary>«2.2»; "beat 2", «доли 2» (the Russian in the genitive, after «до»): a beat of a bar the sentence has named.</summary>
    public string Beat(int bar, int beat) => Numerals ? $"{bar}.{beat}" : Words.T($"beat {beat}", $"доли {beat}");

    /// <summary>The sentence with its full stop, which a bar's own point at its end already is («…в 4.»).</summary>
    public static string Ended(string sentence)
    {
        ArgumentNullException.ThrowIfNull(sentence);
        return sentence.EndsWith('.') ? sentence : sentence + ".";
    }

    /// <summary>A run of bars on the screen: «8.», «5–8», from the pickup «0.3–4».</summary>
    private string Run((int First, int Last) run) =>
        run.First == run.Last ? $"{run.First}." : $"{(run.First == 0 && PickupBeat is { } beat ? $"0.{beat}" : $"{run.First}")}–{run.Last}";
}