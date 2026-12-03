using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>What became of a bass note at an onset: as the lines have it, an octave higher, or left out.</summary>
internal enum BassChoice
{
    AsWritten,
    OctaveUp,
    LeftOut,
}

/// <summary>One way to play an onset: the notes still held from before, the notes struck, and what became of the bass.</summary>
internal sealed record FretOption(IReadOnlyList<GuitarNote> Held, IReadOnlyList<GuitarNote> Struck, BassChoice Bass, int Penalty)
{
    public IReadOnlyList<GuitarNote> Sounding => [.. Held, .. Struck];
}

/// <summary>An onset of the guitar version: the notes held from before it, by id, and its ways to play it.</summary>
internal sealed record FretGroup(Tick At, IReadOnlyList<string> Held, IReadOnlyList<FretOption> Options);

/// <summary>A way to play an onset on the fretboard: its option, a position for each note sounding, and what it costs.</summary>
internal sealed record FretChoice(FretOption Option, IReadOnlyList<FretPosition> Positions, int Cost)
{
    /// <summary>Where the hand can be (<see cref="Fretboard.HandOf"/>); null when every string is open.</summary>
    public (int Low, int High)? Hand => Fretboard.HandOf(Positions);

    /// <summary>The frets the hand spans, from the lowest fretted note to the highest; 0 with one or none.</summary>
    public int Stretch => Fretboard.StretchOf(Positions);
}

/// <summary>
/// Lays the guitar version on the fretboard (decision record 0038), the prototype's rules in hundredths: the onsets as a
/// path (Viterbi), each onset's ways to play it the states. A way is playable when every note has its own string, at most
/// four fretted notes span at most <see cref="MaxStretch"/> frets, and the melody is on a higher string than every other
/// note sounding (so it rings on top). Each struck note's place costs for frets above the 7th and gains for an open string
/// («Внизу грифа»: costs for every fret); a note held on was paid for where it was struck. A way costs for a stretch over two
/// frets and, with «Удобно», for every fret the hand rests above the 4th. Moving the hand costs by the frets it must move
/// from where it last was (<see cref="Shift"/>: open strings do not place it; less for «Внизу грифа»), and more for a
/// jump over four; a held note played on another string costs most. At each onset the cheapest
/// <see cref="Kept"/> ways go on. Integer costs, ties to the way found first: the same notes give the same path.
/// </summary>
internal static class Fretboard
{
    /// <summary>The most frets the hand spans.</summary>
    public const int MaxStretch = 4;

    /// <summary>The most fretted notes: four fingers.</summary>
    public const int MaxFingers = 4;

    /// <summary>The ways to play an onset kept for the path.</summary>
    public const int Kept = 16;

    /// <summary>What playing the bass an octave higher costs.</summary>
    public const int BassUpPenalty = 250;

    /// <summary>What leaving the bass out costs.</summary>
    public const int BassLeftOutPenalty = 700;

    /// <summary>The highest the bass goes when it moves up an octave: five semitones over its octave.</summary>
    public const int BassUpReach = 17;

    /// <summary>«Удобно»: the hand is best in the first positions, its first finger at the 4th fret or lower.</summary>
    private const int FirstPositions = 4;

    /// <summary>«Удобно»: what each fret the hand's first finger must rest above <see cref="FirstPositions"/> costs.</summary>
    private const int PositionCost = 20;

    private const int HighFret = 7;
    private const int HighFretCost = 25;
    private const int OpenGain = 30;
    private const int StretchCost = 60;
    private const int LowFretCost = 40;
    private const int MovedHeldCost = 800;
    private const int JumpCost = 100;
    private const int LetGoCost = 300;

    /// <summary>A step the path cannot take.</summary>
    private const long Forbidden = 1_000_000_000;
    private const int Jump = 4;

    /// <summary>
    /// The onsets of the notes, each with the notes held from before and its ways to play it: the struck notes as written;
    /// where a bass is struck, also an octave higher (when it stays under the melody and within <see cref="BassUpReach"/>
    /// of the lowest note) and without it; each held bass as it was struck (either octave) or let go.
    /// </summary>
    public static IReadOnlyList<FretGroup> Groups(IReadOnlyList<GuitarNote> notes, int lowest) =>
        [.. notes.OrderBy(static note => note.Note.Span.Onset).ThenBy(static note => note.Voice).GroupBy(static note => note.Note.Span.Onset).Select(onset =>
        {
            GuitarNote[] struck = [.. onset];
            GuitarNote[] held = [.. notes.Where(note => note.Note.Span.Onset < onset.Key && onset.Key < note.Note.Span.End)];
            return new FretGroup(onset.Key, [.. held.Select(static note => note.Id)], Options(held, struck, lowest));
        })];

    /// <summary>The cheapest path through the onsets: one way to play each.</summary>
    public static IReadOnlyList<FretChoice> Lay(IReadOnlyList<FretGroup> groups, GuitarInstrument instrument, int capo, FingeringStrategy strategy)
    {
        FretChoice[][] states = [.. groups.Select(group => Candidates(group, instrument, capo, strategy))];
        if (states.Length == 0)
        {
            return [];
        }

        // Each state keeps where the hand last was: an onset on open strings alone leaves it there.
        var best = new (long Total, int From, (int Low, int High)? Hand)[states.Length][];
        best[0] = [.. states[0].Select(static choice => ((long)choice.Cost, -1, choice.Hand))];
        for (int index = 1; index < states.Length; index++)
        {
            FretChoice[] before = states[index - 1];
            best[index] = [.. states[index].Select(choice =>
            {
                (long Total, int From, (int Low, int High)? Hand) cheapest = (long.MaxValue, -1, null);
                for (int from = 0; from < before.Length; from++)
                {
                    (long Total, int From, (int Low, int High)? Hand) was = best[index - 1][from];
                    long total = was.Total + choice.Cost + Move(before[from], was.Hand, choice, groups[index].Held, strategy);
                    if (total < cheapest.Total)
                    {
                        cheapest = (total, from, choice.Hand ?? was.Hand);
                    }
                }

                return cheapest;
            })];
        }

        var path = new FretChoice[states.Length];
        int at = 0;
        for (int index = 1; index < best[^1].Length; index++)
        {
            at = best[^1][index].Total < best[^1][at].Total ? index : at;
        }

        for (int index = states.Length - 1; index >= 0; index--)
        {
            path[index] = states[index][at];
            at = best[index][at].From;
        }

        return path;
    }

    /// <summary>
    /// The other positions a note can take in the way chosen for the onset it is struck at, every other note staying where
    /// it is: the instrument's places for its pitch where the way stays playable, from the 1st string down.
    /// </summary>
    public static IReadOnlyList<FretPosition> Alternatives(FretChoice choice, int index, GuitarInstrument instrument, int capo) =>
        Alternatives(choice.Option.Sounding, choice.Positions, index, instrument, capo);

    /// <summary>
    /// The other positions the note at <paramref name="index"/> of the notes <paramref name="sounding"/> together can take,
    /// every other note staying at its place in <paramref name="positions"/>: the instrument's places for its pitch where the
    /// notes stay playable, from the 1st string down.
    /// </summary>
    public static IReadOnlyList<FretPosition> Alternatives(IReadOnlyList<GuitarNote> sounding, IReadOnlyList<FretPosition> positions, int index, GuitarInstrument instrument, int capo) =>
        [.. instrument.Positions(sounding[index].Pitch, capo)
            .Where(position => position != positions[index])
            .Where(position => Playable(sounding, [.. positions.Select((other, at) => at == index ? position : other)]))];

    /// <summary>
    /// Where the hand can be: the frets its first finger can rest on and still reach every fretted note, a finger a fret
    /// (from the highest fretted note less three up to the lowest; the lowest alone where they stretch further). Open
    /// strings do not place the hand; null when every string is open.
    /// </summary>
    public static (int Low, int High)? HandOf(IReadOnlyList<FretPosition> positions)
    {
        int[] fretted = [.. positions.Where(static position => position.Fret > 0).Select(static position => position.Fret)];
        return fretted.Length == 0 ? null : (Math.Min(fretted.Min(), Math.Max(1, fretted.Max() - (MaxFingers - 1))), fretted.Min());
    }

    /// <summary>The frets fretted positions span: from the lowest to the highest; 0 with one or none.</summary>
    public static int StretchOf(IReadOnlyList<FretPosition> positions)
    {
        int[] fretted = [.. positions.Where(static position => position.Fret > 0).Select(static position => position.Fret)];
        return fretted.Length < 2 ? 0 : fretted.Max() - fretted.Min();
    }

    private static List<FretOption> Options(GuitarNote[] held, GuitarNote[] struck, int lowest)
    {
        GuitarNote[] melody = [.. struck.Concat(held).Where(static note => note.Voice == GuitarVoice.Melody)];
        bool CanGoUp(GuitarNote bass) => bass.Pitch + 12 <= lowest + BassUpReach && melody.All(note => note.Pitch > bass.Pitch + 12);
        GuitarNote? bass = struck.FirstOrDefault(static note => note.Voice == GuitarVoice.Bass);
        GuitarNote[] without = [.. struck.Where(note => note != bass)];
        var options = new List<FretOption>();
        foreach (GuitarNote[] holding in Holdings(held, CanGoUp))
        {
            options.Add(new FretOption(holding, struck, BassChoice.AsWritten, 0));
            if (bass is not null && CanGoUp(bass))
            {
                options.Add(new FretOption(holding, [.. without, bass.MovedBy(12)], BassChoice.OctaveUp, BassUpPenalty));
            }

            if (bass is not null)
            {
                options.Add(new FretOption(holding, without, BassChoice.LeftOut, BassLeftOutPenalty));
            }
        }

        return options;
    }

    /// <summary>The ways the held notes may still sound: the melody as it is, each bass in its octave, an octave higher, or let go.</summary>
    private static IEnumerable<GuitarNote[]> Holdings(GuitarNote[] held, Func<GuitarNote, bool> canGoUp)
    {
        IEnumerable<GuitarNote[]> holdings = [[]];
        foreach (GuitarNote note in held)
        {
            GuitarNote?[] ways = note.Voice == GuitarVoice.Melody ? [note] : canGoUp(note) ? [note, note.MovedBy(12), null] : [note, null];
            holdings = holdings.SelectMany(holding => ways.Select(way => way is null ? holding : (GuitarNote[])[.. holding, way]));
        }

        return holdings;
    }

    /// <summary>The cheapest <see cref="Kept"/> ways to play an onset, cheapest first, ties in the order found.</summary>
    private static FretChoice[] Candidates(FretGroup group, GuitarInstrument instrument, int capo, FingeringStrategy strategy)
    {
        FretChoice[] ways = [.. group.Options
            .SelectMany(option => Ways(option, instrument, capo).Select(positions => new FretChoice(option, positions, Cost(positions, option.Held.Count, strategy) + option.Penalty)))
            .Select((choice, order) => (Choice: choice, Order: order))
            .OrderBy(static entry => entry.Choice.Cost)
            .ThenBy(static entry => entry.Order)
            .Select(static entry => entry.Choice)];
        // The cheapest way that holds no bass stays too, so the path can always let a bass go.
        FretChoice? letGo = ways.FirstOrDefault(static way => way.Option.Held.All(static note => note.Voice == GuitarVoice.Melody));
        ways = [.. ways.Take(Kept), .. letGo is not null && Array.IndexOf(ways, letGo) >= Kept ? [letGo] : Array.Empty<FretChoice>()];
        return ways.Length > 0
            ? ways
            : throw new InvalidOperationException($"No way to play the notes at {group.At.Value}t: the melody is always in the guitar's range.");
    }

    /// <summary>Every playable way to play an option's notes, each note on one of its strings, from the 1st string down.</summary>
    private static IEnumerable<FretPosition[]> Ways(FretOption option, GuitarInstrument instrument, int capo)
    {
        IReadOnlyList<GuitarNote> sounding = option.Sounding;
        IEnumerable<FretPosition[]> ways = [[]];
        foreach (GuitarNote note in sounding)
        {
            IReadOnlyList<FretPosition> places = instrument.Positions(note.Pitch, capo);
            ways = ways.SelectMany(way => places.Where(place => way.All(taken => taken.String != place.String)).Select(place => (FretPosition[])[.. way, place]));
        }

        return ways.Where(way => Playable(sounding, way));
    }

    /// <summary>Each note on its own string, at most four fretted within <see cref="MaxStretch"/> frets, the melody on the highest string.</summary>
    public static bool Playable(IReadOnlyList<GuitarNote> sounding, IReadOnlyList<FretPosition> positions)
    {
        if (positions.Select(static position => position.String).Distinct().Count() != positions.Count
            || positions.Count(static position => position.Fret > 0) > MaxFingers
            || StretchOf(positions) > MaxStretch)
        {
            return false;
        }

        int melody = sounding.ToList().FindIndex(static note => note.Voice == GuitarVoice.Melody);
        return melody < 0 || positions.Where((_, index) => index != melody).All(other => other.String > positions[melody].String);
    }

    /// <summary>
    /// What a way costs: each struck note's place (the <paramref name="held"/> notes first were paid for where they were
    /// struck), the hand's position and its stretch with every note sounding.
    /// </summary>
    private static int Cost(IReadOnlyList<FretPosition> positions, int held, FingeringStrategy strategy)
    {
        int cost = 0;
        foreach (FretPosition position in positions.Skip(held))
        {
            cost += position.Fret > HighFret ? HighFretCost * (position.Fret - HighFret) : 0;
            cost -= position.Fret == 0 ? OpenGain : 0;
            cost += strategy == FingeringStrategy.Low ? LowFretCost * position.Fret : 0;
        }

        cost += strategy == FingeringStrategy.Comfortable && HandOf(positions) is { } hand ? PositionCost * Math.Max(0, hand.Low - FirstPositions) : 0;
        return cost + (StretchCost * Math.Max(0, StretchOf(positions) - 2));
    }

    /// <summary>
    /// What going from one way to the next costs: moving the hand, a held note on another place, a bass let go before its
    /// end; a held note that was not sounding, or sounds at another pitch, cannot follow (<see cref="Forbidden"/>).
    /// </summary>
    /// <param name="hand">Where the hand was at <paramref name="from"/>, or last before it when it was all open strings.</param>
    private static long Move(FretChoice from, (int Low, int High)? hand, FretChoice to, IReadOnlyList<string> held, FingeringStrategy strategy)
    {
        long cost = 0;
        IReadOnlyList<GuitarNote> before = from.Option.Sounding;
        IReadOnlyList<GuitarNote> after = to.Option.Sounding;
        foreach (string id in held)
        {
            int was = IndexOf(before, id);
            int now = IndexOf(after, id);
            if (now >= 0 && (was < 0 || before[was].Pitch != after[now].Pitch))
            {
                return Forbidden;
            }

            cost += now < 0 ? (was >= 0 ? LetGoCost : 0) : from.Positions[was] != to.Positions[now] ? MovedHeldCost : 0;
        }

        int frets = Shift(hand, to.Hand);
        return cost + ((strategy == FingeringStrategy.Low ? 30 : 80) * frets) + (frets > Jump ? JumpCost : 0);
    }

    /// <summary>The frets the hand moves from where it was to where it must be: none while a place it can rest on reaches both, or for open strings alone.</summary>
    public static int Shift((int Low, int High)? from, (int Low, int High)? to) =>
        from is { } a && to is { } b ? Math.Max(0, Math.Max(a.Low - b.High, b.Low - a.High)) : 0;

    private static int IndexOf(IReadOnlyList<GuitarNote> notes, string id)
    {
        for (int index = 0; index < notes.Count; index++)
        {
            if (notes[index].Id == id)
            {
                return index;
            }
        }

        return -1;
    }
}