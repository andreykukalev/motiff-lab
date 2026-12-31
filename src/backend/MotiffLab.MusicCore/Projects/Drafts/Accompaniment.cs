using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The notes of an accompaniment on the chords of a place (brief 4.10.6): one bar of the pattern for each bar of the place,
/// all in the left hand, so the musician plays over them. A bar without a chord is silent. Unlike V2
/// (<see cref="Variations.AccompanimentPattern"/>), which lays out again what the left hand already plays, it needs only
/// chords. Pure and deterministic: the app writes the notes by these rules, no AI does. Every note is inferred.
/// </summary>
internal static class Accompaniment
{
    private const long Quarter = CanonicalTime.TicksPerQuarter;

    /// <summary>The lowest C, in which octave a bass root is taken: C2 to B2.</summary>
    private const int LowestRoot = 36;

    /// <summary>The octave the tones of a struck chord are taken in, E3 to D♯4: any chord lies under one hand there, the common tones of neighbouring chords stay in place, and it is clear of the bass.</summary>
    private const int LowestTone = 52;

    /// <summary>The octave of an Alberti bass's root, G2 to F♯3.</summary>
    private const int LowestAlberti = 43;

    /// <summary>The finest step of an Alberti bass, a 32nd.</summary>
    private const long Finest = Quarter / 8;

    /// <summary>The harmony's chord of each bar: its root on the letter the harmony lane writes, without its bass.</summary>
    public static AccompanimentChord ChordOf(ChordRoundBar bar, DnaChord? chord) => bar.State switch
    {
        ChordRoundState.Sounds when chord is not null => new(chord.Own?.Root ?? chord.Chord.SpelledIn(chord.Key)[0], chord.Chord.Quality),
        ChordRoundState.Unnamed => new(null, Unnamed: true),
        _ => AccompanimentChord.Silence,
    };

    /// <summary>
    /// The meter of the pattern over the bars <paramref name="written"/>: an Alberti bass goes in any, the others in 4/4,
    /// which is the place's own where its bars are four quarters long; null for the place's own.
    /// </summary>
    public static TimeSignature? MeterOver(AccompanimentStyle style, IReadOnlyList<AssemblyBar> written) =>
        style == AccompanimentStyle.Alberti || written.All(static bar => bar.Signature.BarTicks == 4 * Quarter) ? null : TimeSignature.CommonTime;

    /// <summary>The accompaniment in place of <paramref name="written"/>, at its tempo and in its key.</summary>
    /// <exception cref="InvalidOperationException">No bar has a chord, or the place has other bars than its chords were taken for; the message is the musician's.</exception>
    public static SourceMusic Of(SourceMusic written, TryAccompaniment made, Words words)
    {
        ArgumentNullException.ThrowIfNull(written);
        ArgumentNullException.ThrowIfNull(made);
        if (made.Chords.Count != written.Bars.Count)
        {
            throw new InvalidOperationException(words.T(
                "The place has other bars now than this accompaniment was built for. Put the accompaniment again.",
                "В месте теперь другие такты, чем те, на которые построено сопровождение. Положите сопровождение ещё раз."));
        }

        if (made.Chords.All(static chord => chord.Root is null))
        {
            throw new InvalidOperationException(words.T("There is no chord here to build on.", "Здесь нет ни одного аккорда, на котором строить."));
        }

        AssemblyBar[] bars = Bars(written, MeterOver(made.Style, written.Bars));
        List<Note> notes = [];
        foreach ((int index, AssemblyBar bar) in bars.Index())
        {
            if (made.Chords[index].Root is { } root)
            {
                notes.AddRange(InBar(made.Style, new ChordLabel(root.PitchClass, made.Chords[index].Quality), bar, index));
            }
        }

        return new SourceMusic(notes, bars, Tempos(written, bars), Keys(written, bars));
    }

    /// <summary>A whole bar of <paramref name="meter"/> for each of the place's, a pickup as long as it is; the place's own bars for null.</summary>
    private static AssemblyBar[] Bars(SourceMusic written, TimeSignature? meter)
    {
        if (meter is not { } signature)
        {
            return [.. written.Bars];
        }

        long at = 0;
        return [.. written.Bars.Select((bar, index) =>
        {
            var span = new TickSpan(new Tick(at), index == 0 && written.HasPickup ? Math.Min(bar.Span.Duration, signature.BarTicks) : signature.BarTicks);
            at = span.End.Value;
            return new AssemblyBar(span, signature);
        })];
    }

    private static PlaybackTempo[] Tempos(SourceMusic written, AssemblyBar[] bars) =>
        [.. written.Tempos.Select(tempo => tempo with { At = Under(tempo.At, written, bars) }).GroupBy(static tempo => tempo.At).Select(static same => same.Last())];

    private static KeySignature[] Keys(SourceMusic written, AssemblyBar[] bars) =>
        [.. written.Keys.Select(key => key with { At = Under(key.At, written, bars) }).GroupBy(static key => key.At).Select(static same => same.Last())];

    /// <summary>Where the written position is in the bars built over the written ones: as far into the bar of the same number.</summary>
    private static Tick Under(Tick at, SourceMusic written, AssemblyBar[] bars)
    {
        int index = Math.Max(0, written.Bars.Count(bar => bar.Span.Onset <= at) - 1);
        TickSpan from = written.Bars[index].Span;
        TickSpan to = bars[index].Span;
        return new Tick(to.Onset.Value + ((at.Value - from.Onset.Value) * to.Duration / from.Duration));
    }

    /// <summary>The bar's notes: the pattern's, those past the end of a bar cut short left out and a last one cut with it.</summary>
    private static IEnumerable<Note> InBar(AccompanimentStyle style, ChordLabel chord, AssemblyBar bar, int index)
    {
        IEnumerable<Stroke> strokes = style switch
        {
            AccompanimentStyle.Boogie => Boogie(chord),
            AccompanimentStyle.Stride => Stride(chord),
            AccompanimentStyle.Backbeat => Backbeat(chord),
            _ => Alberti(chord, bar),
        };
        return strokes.Where(stroke => stroke.At < bar.Span.Duration).Select((stroke, number) => new Note
        {
            Id = $"acc_{index}_{number}",
            Pitch = new Pitch(stroke.Pitch),
            Span = new TickSpan(bar.Span.Onset.Offset(stroke.At), Math.Min(stroke.Length, bar.Span.Duration - stroke.At)),
            Velocity = ChordRound.Velocity,
            Track = 0,
            Hand = new Attributed<Hand>(Hand.Left, Attribution.Inferred(HarmonyAnalyzer.ClearConfidence / 100.0)),
            Attribution = Attribution.Inferred(HarmonyAnalyzer.ClearConfidence / 100.0),
        });
    }

    private readonly record struct Stroke(long At, long Length, int Pitch);

    /// <summary>The walking eighths 1 3 5 6 ♭7 6 5 3, the third, fifth and seventh the chord's own; over a diminished seventh, whose sixth is its seventh, the octave is the top.</summary>
    private static IEnumerable<Stroke> Boogie(ChordLabel chord)
    {
        IReadOnlyList<int> tones = chord.Intervals;
        int sixth = chord.Quality == ChordQuality.HalfDiminished7 ? 8 : 9;
        int top = chord.IsSeventh ? tones[3] : 10;
        int[] figure = [0, tones[1], tones[2], sixth, top == sixth ? 12 : top, sixth, tones[2], tones[1]];
        return figure.Select((tone, eighth) => new Stroke(eighth * Quarter / 2, Quarter / 2, LowestRoot + chord.Root + tone));
    }

    /// <summary>The root on 1, the fifth on 3, below the root where the piano's left hand has room, the chord on 2 and 4.</summary>
    private static IEnumerable<Stroke> Stride(ChordLabel chord)
    {
        int root = LowestRoot + chord.Root;
        int fifth = root + chord.Intervals[2];
        return [new Stroke(0, Quarter, root), new Stroke(2 * Quarter, Quarter, fifth - 12 >= LowestRoot ? fifth - 12 : fifth), .. Backbeat(chord)];
    }

    private static IEnumerable<Stroke> Backbeat(ChordLabel chord) =>
        new[] { Quarter, 3 * Quarter }.SelectMany(at => chord.PitchClasses.Select(tone => new Stroke(at, Quarter, From(LowestTone, tone))).OrderBy(static stroke => stroke.Pitch));

    /// <summary>
    /// Low, high, middle, high over the chord in root position (a seventh is its high tone), in halves of the meter's beat
    /// but never slower than eighths: by fours, by sixes in a compound meter, and the last six together where fours do not
    /// come out, as in 3/8 and 3/4.
    /// </summary>
    private static IEnumerable<Stroke> Alberti(ChordLabel chord, AssemblyBar bar)
    {
        TimeSignature meter = bar.Signature;
        int root = From(LowestAlberti, chord.Root);
        int[] figure = [root, root + chord.Intervals[^1], root + chord.Intervals[1], root + chord.Intervals[^1]];
        long step = Math.Max(Finest, Math.Min(Quarter / 2, 4 * Quarter / meter.Denominator / 2));
        long count = ((bar.Span.Duration - 1) / step) + 1;
        bool compound = meter.Denominator >= 8 && meter.Numerator > 3 && meter.Numerator % 3 == 0;
        for (long from = 0; from < count;)
        {
            long group = compound || count - from == 6 ? 6 : 4;
            for (long unit = 0; unit < group; unit++)
            {
                yield return new Stroke((from + unit) * step, step, figure[unit == 4 ? 2 : unit % 4]);
            }

            from += group;
        }
    }

    /// <summary>The key of <paramref name="pitchClass"/> in the octave from <paramref name="lowest"/> up.</summary>
    private static int From(int lowest, int pitchClass) => lowest + ((((pitchClass - lowest) % 12) + 12) % 12);
}
