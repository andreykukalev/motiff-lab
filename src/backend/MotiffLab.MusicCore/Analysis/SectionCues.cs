using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The facts <see cref="SectionFinder"/> reads a boundary from, each with its weight and its words. A
/// cue says only what the file shows at the bar: the bar line, the heading as written, the new key, time signature or
/// tempo, the bars of rest or the seconds of silence before it.
/// </summary>
internal static partial class SectionCues
{
    private const double FinalWeight = 0.45;
    private const double DoubleWeight = 0.3;
    private const double MovementWeight = 0.5;
    private const double TempoWordWeight = 0.2;
    private const double RehearsalWeight = 0.15;
    private const double KeyWeight = 0.3;
    private const double MeterWeight = 0.2;
    private const double TempoWeight = 0.2;
    private const double RestWeight = 0.2;
    private const double LongRestWeight = 0.3;
    private const double SilenceWeight = 0.45;
    private const double LongSilenceWeight = 0.6;
    private const double HeardWeight = 0.15;

    /// <summary>The bars a new tempo must hold for to count: a ritardando's steps do not.</summary>
    private const int TempoHoldsBars = 2;

    /// <summary>Headings that name a movement or a section, as scores write them (Italian, French, German, English, Russian).</summary>
    private static readonly string[] s_movements =
    [
        "menuet", "menuetto", "minuetto", "minuet", "trio", "scherzo", "rondo", "finale", "coda", "var.", "variation", "variazione",
        "thema", "tema", "theme", "aria", "prelude", "prélude", "preludio", "fugue", "fuga", "allemande", "courante", "sarabande",
        "gigue", "gavotte", "bourrée", "bourree", "polonaise", "mazurka", "valse", "waltz", "walzer", "intermezzo", "movement",
        "mvt", "satz", "часть", "вариация", "тема", "кода",
    ];

    /// <summary>
    /// The cues the notation states: bar lines, headings, rehearsal marks, keys, time signatures and tempos. A recording
    /// states none: its bars and tempo are fitted to the playing (<c>BarGrid</c>), so their changes say nothing of its form.
    /// </summary>
    public static void Notation(SectionEvidence evidence, Action<Tick, SectionCue> add)
    {
        if (evidence.Heard)
        {
            return;
        }

        foreach (MusicXmlBarline barline in evidence.Barlines.Where(barline => !barline.IsRepeat && (barline.IsFinal || barline.IsDouble)).DistinctBy(barline => barline.At))
        {
            add(barline.At, evidence.Barlines.Any(other => other.At == barline.At && other.IsFinal)
                ? new SectionCue(SectionCueKind.FinalBarline, FinalWeight, w => w.Say("analysis.sectionCues.finalBarLine"))
                : new SectionCue(SectionCueKind.DoubleBarline, DoubleWeight, w => w.Say("analysis.sectionCues.doubleBarLine")));
        }

        Texts(evidence, add);
        Keys(evidence, add);
        IReadOnlyList<MeterChange> meters = evidence.Meter.Changes;
        for (int index = 1; index < meters.Count; index++)
        {
            if (meters[index].Signature != meters[index - 1].Signature && meters[index].Position.Value > evidence.Meter.PickupDuration)
            {
                string signature = meters[index].Signature.ToString();
                add(meters[index].Position, new SectionCue(SectionCueKind.MeterChange, MeterWeight, w => w.Say("analysis.sectionCues.timeSignatureChangesTo", ("signature", signature))));
            }
        }

        Tempos(evidence, add);
    }

    /// <summary>Whole bars without a sounding note between the end of one note and the onset of the next; null for none.</summary>
    public static SectionCue? Rest(MeterMap meter, Tick silent, Tick next)
    {
        int bars = 0;
        for (Bar bar = meter.BarAt(silent); bar.Span.End <= next; bar = meter.GetBar(bar.Number + 1))
        {
            bars += bar.Span.Onset >= silent ? 1 : 0;
        }

        return bars == 0 ? null : new SectionCue(
            SectionCueKind.Rest,
            bars == 1 ? RestWeight : LongRestWeight,
            w => w.Say("analysis.sectionCues.barsOfRestBefore", ("bars", bars)));
    }

    /// <summary>Seconds of silence in a recording before the boundary.</summary>
    public static SectionCue Silence(long microseconds, bool isLong)
    {
        int seconds = (int)((microseconds + 500_000) / 1_000_000);
        return new SectionCue(SectionCueKind.Silence, isLong ? LongSilenceWeight : SilenceWeight, w => w.Say("analysis.sectionCues.sOfSilenceBefore", ("seconds", seconds))) { Microseconds = microseconds };
    }

    /// <summary>
    /// A silence that alone is not a boundary between pieces (Andrei, 2026-11-12: a pause without a change of key or tempo
    /// is not one), proposed only to make up the number of pieces the player gave.
    /// </summary>
    public static SectionCue SameMusic() => new(
        SectionCueKind.SameMusic,
        0,
        static w => w.Say("analysis.sectionCues.onlyAPauseTheKey"));

    /// <summary>The keys the music around a silence fits best: a hearing, said as one.</summary>
    public static SectionCue HeardKey(MusicalKey before, MusicalKey after) => new(
        SectionCueKind.HeardKey,
        HeardWeight,
        w => w.Say("analysis.sectionCues.soundsLikeBeforeAndAfter", ("before", before.NameIn(w)), ("after", after.NameIn(w))));

    /// <summary>The tempos kept before and after a silence, as microseconds per quarter.</summary>
    public static SectionCue HeardTempo(int before, int after) => new(
        SectionCueKind.HeardTempo,
        HeardWeight,
        w => w.Say("analysis.sectionCues.tempoAboutBeforeAndAbout", ("bpm", Bpm(before)), ("bpm2", Bpm(after))));

    public static SectionCue Opening(bool heard) => heard
        ? new SectionCue(SectionCueKind.Opening, 0, w => w.Say("analysis.sectionCues.theStartOfTheRecording"))
        : new SectionCue(SectionCueKind.Opening, 0, w => w.Say("analysis.sectionCues.theStartOfThePiece"));

    /// <summary>The headings and rehearsal marks written at the start of a bar, each text once.</summary>
    private static void Texts(SectionEvidence evidence, Action<Tick, SectionCue> add)
    {
        foreach (MusicXmlText text in evidence.Texts.DistinctBy(text => (text.At, text.Text)))
        {
            Bar bar = evidence.Meter.BarAt(text.At);
            if (text.At.Value - bar.Span.Onset.Value >= bar.Signature.BeatTicks || Heading(text) is not { } cue)
            {
                continue;
            }

            add(text.At, cue);
        }
    }

    private static SectionCue? Heading(MusicXmlText text)
    {
        string written = text.Text.Trim();
        if (text.IsRehearsal)
        {
            return new SectionCue(SectionCueKind.Rehearsal, RehearsalWeight, w => w.Say("analysis.sectionCues.rehearsalMark", ("written", written)));
        }

        double weight = Numbered().IsMatch(written) || s_movements.Any(word => TempoWords.At(written, 0, word))
            ? MovementWeight
            : TempoWords.Start(written) || text.IsBold ? TempoWordWeight : 0; // Any other heading set in bold counts as much.
        return weight == 0 ? null : new SectionCue(SectionCueKind.Heading, weight, w => w.Say("analysis.sectionCues.heading", ("written", written)), written);
    }

    /// <summary>"II. Andante", "2. Menuet": a movement's number.</summary>
    [GeneratedRegex(@"^(?:[IVX]{1,4}|\d{1,2})\.\s", RegexOptions.CultureInvariant)]
    private static partial Regex Numbered();

    /// <summary>Each new key signature: its key when the mode is written, else its sharps or flats.</summary>
    private static void Keys(SectionEvidence evidence, Action<Tick, SectionCue> add)
    {
        KeySignature[] keys = [.. evidence.Keys.OrderBy(key => key.At)];
        for (int index = 1; index < keys.Length; index++)
        {
            KeySignature key = keys[index];
            if (key.Fifths == keys[index - 1].Fifths && key.Mode == keys[index - 1].Mode)
            {
                continue;
            }

            add(key.At, key.Mode is { } mode
                ? new SectionCue(SectionCueKind.KeyChange, KeyWeight, w => w.Say("analysis.sectionCues.keyChangesTo", ("value", new MusicalKey(key.Fifths, mode).NameIn(w))))
                : new SectionCue(SectionCueKind.KeyChange, KeyWeight, w => w.Say("analysis.sectionCues.newKeySignature", ("signs", Signs(key.Fifths, w)))));
        }
    }

    private static string Signs(int fifths, Words w) => fifths switch
    {
        0 => w.AccidentalsLabel(0),
        > 0 => $"{fifths} ♯",
        _ => $"{-fifths} ♭",
    };

    private static void Tempos(SectionEvidence evidence, Action<Tick, SectionCue> add)
    {
        foreach (PlaybackTempo tempo in NewTempos(evidence.Tempos, evidence.Meter))
        {
            int bpm = Bpm(tempo.MicrosecondsPerQuarter);
            add(tempo.At, new SectionCue(SectionCueKind.TempoChange, TempoWeight, w => w.Say("analysis.sectionCues.tempoChangesToQuarter", ("bpm", bpm))));
        }
    }

    /// <summary>The tempos of <paramref name="tempos"/> that are new where they stand: each a tenth or more from the one before and holding for <see cref="TempoHoldsBars"/> bars.</summary>
    public static IEnumerable<PlaybackTempo> NewTempos(IReadOnlyList<PlaybackTempo> tempos, MeterMap meter)
    {
        PlaybackTempo[] ordered = [.. tempos.OrderBy(tempo => tempo.At)];
        for (int index = 1; index < ordered.Length; index++)
        {
            long before = ordered[index - 1].MicrosecondsPerQuarter, now = ordered[index].MicrosecondsPerQuarter;
            bool changes = before * 10 >= now * 11 || now * 10 >= before * 11;
            bool holds = index + 1 == ordered.Length || meter.BarAt(ordered[index + 1].At).Number - meter.BarAt(ordered[index].At).Number >= TempoHoldsBars;
            if (changes && holds)
            {
                yield return ordered[index];
            }
        }
    }

    private static int Bpm(int microsecondsPerQuarter) => (int)((60_000_000L + (microsecondsPerQuarter / 2)) / microsecondsPerQuarter);
}