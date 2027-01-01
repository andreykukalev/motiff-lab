using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// How a sentence that a screen of version 2.0 shows writes a bar's address (kit «Полка», «Такты числами»; Andrei,
/// 22.12.2026). On the screen numerals alone, the same in both languages: a bar «8.», bars «5–8», from a pickup «0.3–4»
/// with the beat the pickup starts in, several «1., 3., 5–8», after «в» «в 1. и 3.», a position «6.2», a stretch that starts
/// or ends inside a bar «4.3–8» (<see cref="BarSpan"/>). For a screen reader the word («такт 8», «такты 5–8», «такт 6,
/// доля 2», «с затакта по такт 4»), since a synthesiser reads «6.2» as a
/// fraction. A sentence is built once with each and answered as its text and its spoken text. The app writes its own
/// texts by BarBeat.swift; one table of cases (tests/contracts/bar-text.json) holds both to the same. So does an answer of
/// the assistant, whose places and names of facts the screen shows. Every other sentence, the assistant's facts among
/// them, names its bars by <see cref="Words"/> (<c>Words.Bars</c>), not here.
/// </summary>
/// <param name="Words">The language of the sentence, and the words of a spoken address.</param>
/// <param name="Numerals">Whether the address is written for the screen.</param>
/// <param name="Pickup">Where the piece's pickup starts, its beat counted as in its full bar; null with no pickup.</param>
internal readonly record struct BarText(Words Words, bool Numerals, BeatPlace? Pickup = null)
{
    /// <summary>The address in words, for a screen reader.</summary>
    public static BarText Spoken(Words words) => new(words, false);

    /// <summary>
    /// The address in numerals, for the screen, in a piece of this <paramref name="meter"/>. A pickup that starts between
    /// two beats is written as any position there is: an eighth before 4/4 is the second half of beat 4, «0.4½–4» (E-captions-5).
    /// </summary>
    public static BarText OnScreen(Words words, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(meter);
        return new(words, true, meter.HasPickup ? BeatPlace.Of(meter, Tick.Zero) : null);
    }

    /// <summary>«3., 5–6 и ещё 2»; "bars 3, 5–6 and 2 more", «такт 3», «с затакта по такт 4»: the bars in runs, in order, as a list of their own (after a colon), cut after <paramref name="max"/> runs.</summary>
    public string Bars(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals ? Words.Listed(Runs(inOrder), max, ", ", " ") : Said(inOrder, max, Words.Say("analysis.barText.pickup"), Words.Bars);
    }

    /// <summary>«в 3. и 5–6», «в 1., 3. и ещё 2»; "in bars 3 and 5–6", «в такте 3», «с затакта по такт 4»: the bars inside a sentence.</summary>
    public string In(IReadOnlyList<int> bars, int max)
    {
        int[] inOrder = [.. bars.Distinct().Order()];
        return Numerals
            ? Words.Say("analysis.barText.in", ("runs", Words.JoinedUpTo(Runs(inOrder), max)))
            : Said(inOrder, max, Words.Say("analysis.barText.inThePickup"), Words.InBars);
    }

    /// <summary>«2.1», off the beat «после 2.1»; "bar 2, beat 1", "bar 2, after beat 1", «затакт, доля 3»: a position by its beat.</summary>
    public string At(MetricPosition position)
    {
        bool onBeat = position.BeatOffset == 0;
        if (Numerals)
        {
            return Words.Say("analysis.barText.onBeatBeat", ("onBeat", onBeat), ("beat", Beat(position.Bar, position.Beat)));
        }

        return Words.Say("analysis.barText.beat", ("barName", BarName(position.Bar)), ("onBeat", onBeat), ("beat", position.Beat));
    }

    /// <summary>«2.2»; "beat 2", «доли 2» (the Russian in the genitive, after «до»): a beat of a bar the sentence has named.</summary>
    public string Beat(int bar, int beat) => Numerals ? $"{bar}.{beat}" : Words.Say("analysis.barText.ofBeat", ("beat", beat));

    /// <summary>The sentence with its full stop, which a bar's own point at its end already is («…в 4.»).</summary>
    public static string Ended(string sentence)
    {
        ArgumentNullException.ThrowIfNull(sentence);
        return sentence.EndsWith('.') ? sentence : sentence + ".";
    }

    /// <summary>A bar or a run of them on the screen: «8.», «5–8» or, from the pickup, «0.3–4».</summary>
    public string Run(int first, int last) => first == last ? $"{first}." : $"{Start(first)}–{last}";

    /// <summary>
    /// A stretch as its address writes it: «4.3–8», one beat «4.2», whole bars as <see cref="Run"/>; "from bar 4, beat 3 to
    /// bar 8", «с такта 4, доли 3, по такт 8», one beat «такт 4, доля 2», whole bars «такты 5–8».
    /// </summary>
    public string Span(BarSpan span)
    {
        if (span is { From: null, To: null })
        {
            return Numerals ? Run(span.First, span.Last) : Said([.. Enumerable.Range(span.First, span.Last - span.First + 1)], 1, Words.Say("analysis.barText.pickup"), Words.Bars);
        }

        if (span is { From: { } only, To: { Part: null } same } && (only.Bar, only.Beat) == (same.Bar, same.Beat))
        {
            return Place(only);
        }

        return Numerals
            ? $"{(span.From is { } from ? Place(from) : Start(span.First))}–{(span.To is { } to ? Place(to) : $"{span.Last}")}"
            : Words.Say("analysis.barText.fromTo", ("since", Since(span)), ("until", Until(span)), ("isFrom", span.From is null));
    }

    /// <summary>«4.2», «4.2½»; "bar 4, beat 2 and a half", «такт 4, доля 2 с половиной», «затакт, доля 3»: a position with the part of its beat.</summary>
    public string Place(BeatPlace place) => Numerals ? $"{place.Bar}.{place.Beat}{place.Part?.Sign}" : Words.Say(
        "analysis.barText.barAndBeat", ("barName", BarName(place.Bar)), ("counted", Counted(place)));

    /// <summary>«39.3», «84.», a pickup «0.3»; "bar 4", "the pickup", "bar 4, beat 3", «такта 4», «затакта», «такта 4, доли 3»: where a stretch starts, after "from" and «с».</summary>
    public string Since(BarSpan span)
    {
        if (Numerals)
        {
            return (span.From ?? (span.First == 0 ? Pickup : null)) is { } place ? Place(place) : Run(span.First, span.First);
        }

        string bar = span.First == 0 ? Words.Say("analysis.barText.thePickup") : Words.BarsGenitive(span.First, span.First);
        return span.From is { } from ? Words.Say("analysis.barText.ofBarAndBeat", ("bar", bar), ("counted", Counted(from))) : bar;
    }

    /// <summary>"bar 8", «такт 8», "bar 8, beat 2", «такт 8, долю 2»: where it ends, after "to" and «по».</summary>
    private string Until(BarSpan span) => span.To is { } to ? Words.Say("analysis.barText.placeBarNameCounted", ("place", Place(to)), ("barName", BarName(to.Bar)), ("counted", Counted(to))) : BarName(span.Last);

    /// <summary>«2», «2 с половиной».</summary>
    private string Counted(BeatPlace place) => place.Part is { } part ? $"{place.Beat} {Words.Say(part.Key)}" : $"{place.Beat}";

    private string BarName(int bar) => bar == 0 ? Words.Say("analysis.barText.pickup") : Words.Bars(bar, bar);

    /// <summary>The bar a stretch starts with, a pickup by where it starts.</summary>
    private string Start(int bar) => bar == 0 && Pickup is { } pickup ? Place(pickup) : $"{bar}";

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
        string start = last == 0 ? pickup : Words.Say("analysis.barText.fromThePickupToBar", ("last", last));
        int[] others = [.. bars.Where(bar => bar > last)];
        return others.Length == 0 ? start : $"{start}, {numbered(Words.BarRuns(others, max - 1), others.Length == 1)}";
    }
}