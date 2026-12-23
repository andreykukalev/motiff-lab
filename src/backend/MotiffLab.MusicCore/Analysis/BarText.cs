using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// How a sentence that a screen of version 2.0 shows writes a bar's address (kit «Полка», «Такты числами»; Andrei,
/// 22.12.2026). On the screen numerals alone, the same in both languages: a bar «8.», bars «5–8», from a pickup «0.3–4»
/// with the beat the pickup starts in, several «1., 3., 5–8», after «в» «в 1. и 3.», a position «6.2». For a screen reader
/// the word («такт 8», «такты 5–8», «такт 6, доля 2», «с затакта по такт 4»), since a synthesiser reads «6.2» as a
/// fraction. A sentence is built once with each and answered as its text and its spoken text. The app writes its own
/// texts by BarBeat.swift; one table of cases (tests/contracts/bar-text.json) holds both to the same. So does an answer of
/// the assistant, whose places and names of facts the screen shows. Every other sentence, the assistant's facts among
/// them, names its bars by <see cref="Words"/> (<c>Words.Bars</c>), not here.
/// </summary>
/// <param name="Words">The language of the sentence, and the words of a spoken address.</param>
/// <param name="Numerals">Whether the address is written for the screen.</param>
/// <param name="PickupBeat">The beat the piece's pickup starts in, counted as in its full bar; null with no pickup.</param>
internal readonly record struct BarText(Words Words, bool Numerals, int? PickupBeat = null)
{
    /// <summary>The address in words, for a screen reader.</summary>
    public static BarText Spoken(Words words) => new(words, false);

    /// <summary>
    /// The address in numerals, for the screen, in a piece of this <paramref name="meter"/>. A pickup that starts between
    /// two beats is written with the beat it starts in, as a position is: an eighth before 4/4 is the end of beat 4, «0.4–4» (E-captions-5).
    /// </summary>
    public static BarText OnScreen(Words words, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(meter);
        return new(words, true, meter.HasPickup ? meter.ToPosition(Tick.Zero).Beat : null);
    }

    /// <summary>«3., 5–6 и ещё 2»; "bars 3, 5–6 and 2 more", «такт 3», «с затакта по такт 4»: the bars in runs, in order, as a list of their own (after a colon), cut after <paramref name="max"/> runs.</summary>
    public string Bars(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals ? Words.Listed(Runs(inOrder), max, ", ", " ") : Said(inOrder, max, Words.T("pickup", "затакт"), Words.Bars);
    }

    /// <summary>«в 3. и 5–6», «в 1., 3. и ещё 2»; "in bars 3 and 5–6", «в такте 3», «с затакта по такт 4»: the bars inside a sentence.</summary>
    public string In(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals
            ? $"{Words.T("in", "в")} {Words.JoinedUpTo(Runs(inOrder), max)}"
            : Said(inOrder, max, Words.T("in the pickup", "в затакте"), Words.InBars);
    }

    /// <summary>«2.1», off the beat «после 2.1»; "bar 2, beat 1", "bar 2, after beat 1", «затакт, доля 3»: a position by its beat.</summary>
    public string At(MetricPosition position)
    {
        bool onBeat = position.BeatOffset == 0;
        if (Numerals)
        {
            return $"{(onBeat ? "" : Words.T("after ", "после "))}{Beat(position.Bar, position.Beat)}";
        }

        string bar = position.Bar == 0 ? Words.T("pickup", "затакт") : Words.Bars(position.Bar, position.Bar);
        return $"{bar}, {(onBeat ? Words.T($"beat {position.Beat}", $"доля {position.Beat}") : Words.T($"after beat {position.Beat}", $"после доли {position.Beat}"))}";
    }

    /// <summary>«2.2»; "beat 2", «доли 2» (the Russian in the genitive, after «до»): a beat of a bar the sentence has named.</summary>
    public string Beat(int bar, int beat) => Numerals ? $"{bar}.{beat}" : Words.T($"beat {beat}", $"доли {beat}");

    /// <summary>The sentence with its full stop, which a bar's own point at its end already is («…в 4.»).</summary>
    public static string Ended(string sentence)
    {
        ArgumentNullException.ThrowIfNull(sentence);
        return sentence.EndsWith('.') ? sentence : sentence + ".";
    }

    /// <summary>A bar or a run of them on the screen: «8.», «5–8» or, from the pickup, «0.3–4».</summary>
    public string Run(int first, int last) =>
        first == last ? $"{first}." : $"{(first == 0 && PickupBeat is { } beat ? $"0.{beat}" : $"{first}")}–{last}";

    /// <summary>The runs of bars on the screen, each as <see cref="Run"/> writes it.</summary>
    private string[] Runs(int[] bars)
    {
        BarText text = this;
        return [.. Words.Runs(bars).Select(run => text.Run(run.First, run.Last))];
    }

    /// <summary>
    /// The bars said by <paramref name="numbered"/> («такты 3 и 5», «в тактах 3 и 5»), a pickup by name and never as
    /// bar 0: <paramref name="pickup"/> alone, «с затакта по такт 4» with the bars after it, then the other bars.
    /// </summary>
    private string Said(int[] bars, int max, string pickup, Func<string, bool, string> numbered)
    {
        if (bars is not [0, ..])
        {
            return numbered(Words.BarRuns(bars, max), bars.Length == 1);
        }

        int last = Words.Runs(bars)[0].Last;
        string start = last == 0 ? pickup : Words.T($"from the pickup to bar {last}", $"с затакта по такт {last}");
        int[] others = [.. bars.Where(bar => bar > last)];
        return others.Length == 0 ? start : $"{start}, {numbered(Words.BarRuns(others, max - 1), others.Length == 1)}";
    }
}