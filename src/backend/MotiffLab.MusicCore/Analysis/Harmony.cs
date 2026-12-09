using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The kinds of chord the chord finder names (S1-A3): triads, a suspended fourth, and the common sevenths.</summary>
public enum ChordQuality
{
    Major,
    Minor,
    Diminished,
    Augmented,
    Suspended4,
    Dominant7,
    Major7,
    Minor7,
    HalfDiminished7,
    Diminished7,
}

/// <summary>A chord by its root and kind, without a voicing: "Am", "E7".</summary>
/// <param name="Root">The root's pitch class, 0 (C) to 11 (B).</param>
public readonly record struct ChordLabel(int Root, ChordQuality Quality)
{
    /// <summary>The chord's tones above the root in semitones, root first, then third (or fourth), fifth and seventh.</summary>
    public IReadOnlyList<int> Intervals => Quality switch
    {
        ChordQuality.Major => [0, 4, 7],
        ChordQuality.Minor => [0, 3, 7],
        ChordQuality.Diminished => [0, 3, 6],
        ChordQuality.Augmented => [0, 4, 8],
        ChordQuality.Suspended4 => [0, 5, 7],
        ChordQuality.Dominant7 => [0, 4, 7, 10],
        ChordQuality.Major7 => [0, 4, 7, 11],
        ChordQuality.Minor7 => [0, 3, 7, 10],
        ChordQuality.HalfDiminished7 => [0, 3, 6, 10],
        ChordQuality.Diminished7 => [0, 3, 6, 9],
        _ => throw new ArgumentOutOfRangeException(nameof(Quality), Quality, "Unknown chord quality."),
    };

    /// <summary>The chord's pitch classes in the order of <see cref="Intervals"/>.</summary>
    public IReadOnlyList<int> PitchClasses
    {
        get
        {
            int root = Root;
            return [.. Intervals.Select(interval => (root + interval) % 12)];
        }
    }

    /// <summary>Whether a seventh is part of the chord.</summary>
    public bool IsSeventh => Intervals.Count == 4;

    public bool Contains(int pitchClass) => PitchClasses.Contains(((pitchClass % 12) + 12) % 12);

    /// <summary>Which chord tone a pitch class is: 0 the root, 1 the third (or fourth), 2 the fifth, 3 the seventh; −1 when it is not in the chord.</summary>
    public int Position(int pitchClass)
    {
        int index = 0;
        foreach (int tone in PitchClasses)
        {
            if (tone == ((pitchClass % 12) + 12) % 12)
            {
                return index;
            }

            index++;
        }

        return -1;
    }

    /// <summary>The chord symbol, spelled for a key, with the bass after a slash when it is not the root: "Am", "E/G♯", "Bdim7".</summary>
    public string Symbol(MusicalKey spelling, int? bassPitchClass = null)
    {
        IReadOnlyList<SpelledName> tones = SpelledIn(spelling);
        string symbol = $"{tones[0].Letter}{ChordReference.Suffix(Type)}";
        if (bassPitchClass is not int bass || ((bass % 12) + 12) % 12 == Root)
        {
            return symbol;
        }

        int position = Position(bass);
        return $"{symbol}/{(position >= 0 ? tones[position].Letter : spelling.SpellClass(bass))}";
    }

    /// <summary>The same chord as the Reference names it.</summary>
    internal ChordType Type => Quality switch
    {
        ChordQuality.Major => ChordType.Major,
        ChordQuality.Minor => ChordType.Minor,
        ChordQuality.Diminished => ChordType.Diminished,
        ChordQuality.Augmented => ChordType.Augmented,
        ChordQuality.Suspended4 => ChordType.Sus4,
        ChordQuality.Dominant7 => ChordType.Dominant7,
        ChordQuality.Major7 => ChordType.Major7,
        ChordQuality.Minor7 => ChordType.Minor7,
        ChordQuality.HalfDiminished7 => ChordType.HalfDiminished7,
        ChordQuality.Diminished7 => ChordType.Diminished7,
        _ => throw new ArgumentOutOfRangeException(nameof(Quality), Quality, "Unknown chord quality."),
    };

    /// <summary>
    /// The chord with its root read in a key: a diminished seventh is four minor thirds, the same notes on any of its tones,
    /// so its root is the one a semitone below a step of the key, the leading tone of that step: the tonic's first, then the
    /// others by fifths above it (V, ii, vi, iii, vii, IV). C♯°7 over G in C major is C♯ E G B♭ (vii°7 of ii), not G B♭ D♭
    /// F♭; G♯°7 over B in A minor is the key's own vii°7 (E-hmap-14). Any other chord, or one with no such tone, as it is.
    /// </summary>
    internal ChordLabel RootedIn(MusicalKey key)
    {
        if (Quality != ChordQuality.Diminished7)
        {
            return this;
        }

        IReadOnlyList<int> scale = ScaleSteps.Scale(key);
        ChordLabel chord = this;
        int[] leading = [.. new[] { 0, 4, 1, 5, 2, 6, 3 }.Select(step => (key.TonicPitchClass + scale[step] + 11) % 12).Where(chord.Contains)];
        return leading.Length > 0 ? this with { Root = leading[0] } : this;
    }

    /// <summary>
    /// The chord's tones spelled in a key, in the order of <see cref="Intervals"/>, each on its own letter from the root
    /// (<see cref="ChordReference.Spell"/>; v1.19, E-hmap-2): a root of the key's scale as the key writes it, a white key
    /// outside it natural, a black key on the letter whose tones stray least from the key signature, the key's own
    /// spelling on a tie. Für Elise's B♭ in A minor is B♭ D F, not A♯ C𝄪 E♯; Chopin's F of op. 28/4 stays F, not E♯.
    /// </summary>
    internal IReadOnlyList<SpelledName> SpelledIn(MusicalKey key)
    {
        int[] signature = PitchSpeller.KeyAlterations(key.Fifths);
        SpelledPitch written = PitchSpeller.Spell(60 + Root, key.Fifths);
        var inKey = new SpelledName(written.Step, written.Alter);
        ChordType type = Type;
        if (written.Alter == signature[written.Step] || written.Alter == 0)
        {
            return ChordReference.Spell(inKey, type);
        }

        int root = Root;
        return new[] { inKey, SpelledName.On(written.Step + written.Alter, root) }
            .Select(name => ChordReference.Spell(name, type))
            .MinBy(tones => tones.Sum(tone => Math.Abs(tone.Alter - signature[tone.Step])))!;
    }
}

/// <summary>One chord the finder read: where it sounds, which chord, its bass, how sure the reading is and what else it could be.</summary>
/// <param name="Bass">The lowest note sounding where the chord starts, which gives its inversion.</param>
/// <param name="Confidence">How far the reading is ahead of the next one, from 0 to 99; below <see cref="HarmonyAnalyzer.ClearConfidence"/> it is uncertain.</param>
/// <param name="Alternatives">Up to two other readings that fit nearly as well, best first (FR-A8).</param>
/// <param name="NoteIds">The notes that start in the chord's span, in time order, then by pitch.</param>
public sealed record ChordSpan(TickSpan Span, ChordLabel Chord, Pitch Bass, int Confidence, IReadOnlyList<ChordLabel> Alternatives, IReadOnlyList<string> NoteIds)
{
    /// <summary>0 for root position, 1–3 for the first to third inversion; −1 when the bass is not a chord tone.</summary>
    public int Inversion => Chord.Position(Bass.PitchClass);

    /// <summary>The symbol with the bass when it is not the root: "E/G♯".</summary>
    public string Symbol(MusicalKey spelling) => Chord.Symbol(spelling, Bass.PitchClass);

    /// <summary>
    /// "Rests on recognised notes still to check in bar 5." when some of the chord's notes are recognised notes the
    /// player has still to check (<see cref="NoteDoubt"/>, #352); null otherwise. The finder leaves it null.
    /// </summary>
    public string? Doubt { get; init; }

    /// <summary>Whether the chord is shown as uncertain: its reading is close, or it rests on notes still to check.</summary>
    public bool IsUncertain => Confidence < HarmonyAnalyzer.ClearConfidence || Doubt is not null;

    public bool Equals(ChordSpan? other) =>
        other is not null && Span == other.Span && Chord == other.Chord && Bass == other.Bass && Confidence == other.Confidence
        && Alternatives.SequenceEqual(other.Alternatives) && NoteIds.SequenceEqual(other.NoteIds, StringComparer.Ordinal)
        && Doubt == other.Doubt;

    public override int GetHashCode() => HashCode.Combine(Span, Chord, Bass, Confidence);
}

/// <summary>The harmony of a selection (S1-A3): its chords, its bass line and the facts about them, every one inferred.</summary>
public sealed record HarmonyAnalysis(IReadOnlyList<ChordSpan> Chords, IReadOnlyList<Note> BassLine, IReadOnlyList<MotifFact> Facts)
{
    /// <summary>A selection without harmony: a single line, or notes the finder cannot read as chords.</summary>
    public static HarmonyAnalysis None { get; } = new([], [], []);
}

/// <summary>
/// Chords and bass where two or more notes sound together (S1-A3, #46): chord labels with inversion and alternatives,
/// the bass line, harmonic rhythm, voicing spread and the notes neighbouring chords share. No AI and no floating
/// point: every reading is a rule applied to the notes, and every fact is marked inferred, or uncertain where the
/// reading is close.
/// </summary>
/// <remarks>
/// <para>
/// The finder cuts the passage into beats (a dotted quarter in 6/8, 9/8 and 12/8) and weighs each pitch class by
/// how long it sounds in the beat. It scores every root and <see cref="ChordQuality"/> against those weights: the
/// chord's tones count for it, other tones against it, a missing tone and above all a missing root against it,
/// and the lowest note as the root for it; sevenths and the rarer triads pay a little, so a plain triad wins a
/// near tie; an augmented or a suspended chord counts only when all its tones sound. A beat whose notes all fit the
/// chord before it joins that chord, so an arpeggio or a melody over a held chord is one chord, not one per note. A bar
/// that plays one figure twice is one chord of its own, read among the chords that hold every tone of its figure.
/// </para>
/// <para>
/// Pure and deterministic: the same notes, meter and span give the same chords, ties broken by quality and then
/// root. Variation operations read the same finder (V12, V15) and the Keep check of harmony compares its chords.
/// </para>
/// </remarks>
internal static partial class HarmonyAnalyzer
{
    /// <summary>A reading at least this confident is inferred; a closer one is uncertain (FR-D5).</summary>
    public const int ClearConfidence = 70;

    /// <summary>Another reading within this many points of the best is an alternative, so every uncertain chord names at least one.</summary>
    public const int AlternativeMargin = ClearConfidence - 50;

    /// <summary>The most bass notes the bass fact names one by one.</summary>
    public const int MaxNamedBassNotes = 16;

    private static readonly ChordQuality[] s_qualities = Enum.GetValues<ChordQuality>();

    /// <summary>
    /// The chord of <paramref name="chords"/> (in time order) that sounds longest in <paramref name="bar"/>, the first on a
    /// tie; null where none sounds there. The one rule of a bar's chord: the map's harmony lane and the hands' figures.
    /// </summary>
    internal static ChordSpan? HeldLongest(IReadOnlyList<ChordSpan> chords, TickSpan bar)
    {
        ChordSpan? best = null;
        long longest = 0;
        foreach (ChordSpan chord in chords.TakeWhile(chord => chord.Span.Onset < bar.End))
        {
            long overlap = Math.Min(chord.Span.End.Value, bar.End.Value) - Math.Max(chord.Span.Onset.Value, bar.Onset.Value);
            if (overlap > longest)
            {
                (best, longest) = (chord, overlap);
            }
        }

        return best;
    }

    /// <summary>The chords of the notes in a span, in time order; empty when fewer than two pitch classes ever sound together.</summary>
    /// <param name="key">The key, whose scale tips a near tie towards the chord in it (A minor rather than A major over A and E in A minor); null for none.</param>
    public static IReadOnlyList<ChordSpan> FindChords(IReadOnlyList<Note> notes, MeterMap meter, TickSpan span, MusicalKey? key = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        Note[] inside = [.. notes
            .Where(note => note.Span.Onset < span.End && note.Span.End > span.Onset)
            .OrderBy(static note => note.Span.Onset)
            .ThenBy(static note => note.Pitch.MidiNumber)
            .ThenBy(static note => note.Id, StringComparer.Ordinal)];
        Motifs.MotifTexture texture = Motifs.MotifTexture.Read(inside);
        if (texture.IsSingleLine || inside.Select(static note => note.Pitch.PitchClass).Distinct().Count() < 2)
        {
            return [];
        }

        // A stretch where only the melody sounds, one note after another, holds no chord of its own (S1-A3).
        var bass = texture.Bass.Select(static note => note.Id).ToHashSet(StringComparer.Ordinal);
        var lineOnly = texture.Melody.Where(note => !bass.Contains(note.Id)).Select(static note => note.Id).ToHashSet(StringComparer.Ordinal);
        int[] scale = key is { } inKey ? Scale(inKey) : [];
        var chords = new List<ChordSpan>();
        Segment? current = null;
        foreach ((long from, long to, bool figure) in Windows(inside, meter, span))
        {
            Segment window = Segment.Of(inside, from, to, lineOnly, scale, figure);
            if (window.Total > 0)
            {
                current = Read(current, window, inside, chords);
            }
        }

        if (current is not null)
        {
            chords.Add(Close(current, inside));
        }

        return chords;
    }

    /// <summary>
    /// The chord being read after <paramref name="window"/>: the one before carried on, a new one, or none; a chord the
    /// window ends is added to <paramref name="closed"/>.
    /// </summary>
    private static Segment? Read(Segment? current, Segment window, Note[] notes, List<ChordSpan> closed)
    {
        // Two pitch classes a semitone apart alone are a neighbour note and the tone it turns around (Für Elise's E–D♯
        // between the hands), not a chord of their own (v1.19 plan item 1, E-hmap-1).
        Reading? own = window.Distinct >= 2 && window.Together && !window.IsNeighbourPair ? Best(window) : null;
        if (current is { Figure: true })
        {
            // A bar of one figure carries nothing on but the next bar of one figure on the same chord: that chord held, no
            // change (E-hmap-13).
            if (window.Figure && own?.Chord == Best(current)?.Chord)
            {
                return current.With(window);
            }

            closed.Add(Close(current, notes));
            current = null;
        }

        if (window.Figure && own is not null)
        {
            // A bar that plays one figure twice is one chord of its own (E-hmap-13).
            if (current is not null)
            {
                closed.Add(Close(current, notes));
            }

            return window;
        }

        if (current is not null && Carried(current, window, own) is { } carried)
        {
            return carried;
        }

        if (current is not null)
        {
            closed.Add(Close(current, notes));
        }

        return own is null ? null : window;
    }

    /// <summary>
    /// The chord before with <paramref name="window"/> in it, when the window carries that chord on: its notes fit it, or
    /// read as it, or the hands only turn around one of its tones; null when the window ends it.
    /// </summary>
    private static Segment? Carried(Segment current, Segment window, Reading? own)
    {
        ChordLabel chord = Best(current)!.Value.Chord;
        if (window.Together && window.IsNeighbourPair && window.PitchClasses.Any(chord.Contains))
        {
            // The hands' turn around a tone of the chord before: that chord lasts through it, its weights left as they are.
            return current.Through(window);
        }

        bool fits = window.PitchClasses.All(chord.Contains);
        Segment merged = current.With(window);
        return (own is null && fits) || own?.Chord == chord || (fits && Best(merged)?.Chord == chord) ? merged : null;
    }

    /// <summary>The chords and bass of a selection, with their facts; <see cref="HarmonyAnalysis.None"/> for a single line.</summary>
    /// <param name="key">The key the motif was read in, for spelling; C major when null.</param>
    public static HarmonyAnalysis Analyze(IEnumerable<Note> notes, MeterMap meter, Motifs.MotifSelection selection, MusicalKey? key, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(selection);
        var ids = selection.NoteIds.ToHashSet(StringComparer.Ordinal);
        Note[] chosen = [.. notes.Where(note => ids.Contains(note.Id))
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        Motifs.MotifTexture texture = Motifs.MotifTexture.Read(chosen);
        if (chosen.Length == 0 || texture.IsSingleLine)
        {
            return HarmonyAnalysis.None;
        }

        IReadOnlyList<ChordSpan> chords = FindChords(chosen, meter, selection.Span, key);
        if (chords.Count == 0)
        {
            return HarmonyAnalysis.None;
        }

        return new HarmonyAnalysis(chords, texture.Bass, Facts(Measure(chords, chosen, texture.Bass, meter, selection.Span, key), meter, key, words));
    }

    /// <summary>What the facts are written from (<c>Harmony.Facts.cs</c>): the chords, the bass and what was measured on them.</summary>
    /// <param name="Steps">The chords with consecutive equal chords joined, for the motion.</param>
    /// <param name="Cadence">How the steps end in the key; null without a key, when no motion is read.</param>
    /// <param name="Bars">Bars the selection touches.</param>
    /// <param name="Beats">Beats in the bar where the selection starts.</param>
    /// <param name="Changes">Each change with the pitch classes the two chords share.</param>
    private sealed record Measures(
        IReadOnlyList<ChordSpan> Chords,
        IReadOnlyList<Step> Steps,
        Cadence? Cadence,
        IReadOnlyList<Note> Bass,
        BassMoves Moves,
        HeldBass? Pedal,
        int Bars,
        int Beats,
        IReadOnlyList<Spread> Spreads,
        IReadOnlyList<Change> Changes);

    /// <summary>The bass line's moves between neighbouring notes: a step is one or two semitones, a leap more.</summary>
    private readonly record struct BassMoves(int Count, int Steps, int Leaps, int Repeats);

    /// <summary>A bass held on one pitch (<see cref="Pedal"/>), with the bars it lasts.</summary>
    private sealed record HeldBass(Note[] Notes, int FirstBar, int LastBar);

    /// <summary>A chord's lowest and highest note sounding in it.</summary>
    private readonly record struct Spread(ChordSpan Chord, Note Low, Note High)
    {
        public int Size => High.Pitch.MidiNumber - Low.Pitch.MidiNumber;
    }

    /// <summary>A change of chord, the pitch classes both chords hold, and the notes from the first chord's start to the second's end on them.</summary>
    private sealed record Change(ChordSpan From, ChordSpan To, int[] Shared, IReadOnlyList<string> NoteIds);

    private static Measures Measure(IReadOnlyList<ChordSpan> chords, Note[] notes, IReadOnlyList<Note> bass, MeterMap meter, TickSpan span, MusicalKey? key)
    {
        IReadOnlyList<Step> steps = Steps(chords);
        int[] moves = [.. bass.Zip(bass.Skip(1), static (a, b) => Math.Abs(b.Pitch.MidiNumber - a.Pitch.MidiNumber))];
        HeldBass? pedal = Pedal(bass) is { } held
            ? new HeldBass(held, meter.BarAt(held[0].Span.Onset).Number, meter.BarAt(new Tick(held[^1].Span.End.Value - 1)).Number)
            : null;
        Spread[] spreads = [.. chords.Select(chord =>
        {
            Note[] sounding = [.. notes.Where(note => note.Span.Onset < chord.Span.End && note.Span.End > chord.Span.Onset)];
            return new Spread(chord, sounding.MinBy(static note => note.Pitch.MidiNumber)!, sounding.MaxBy(static note => note.Pitch.MidiNumber)!);
        })];
        var changes = new List<Change>();
        for (int i = 1; i < chords.Count; i++)
        {
            if (chords[i].Chord == chords[i - 1].Chord)
            {
                continue;
            }

            ChordSpan from = chords[i - 1];
            ChordSpan to = chords[i];
            int[] shared = [.. from.Chord.PitchClasses.Where(to.Chord.Contains)];
            string[] ids = [.. notes
                .Where(note => note.Span.Onset >= from.Span.Onset && note.Span.Onset < to.Span.End && shared.Contains(note.Pitch.PitchClass))
                .Select(static note => note.Id)];
            changes.Add(new Change(from, to, shared, ids));
        }

        return new Measures(
            chords,
            steps,
            key is { } inKey ? CadenceOf([.. steps.Select(static step => step.Chord)], inKey) : null,
            bass,
            new BassMoves(moves.Length, moves.Count(static move => move is > 0 and <= 2), moves.Count(static move => move > 2), moves.Count(static move => move == 0)),
            pedal,
            meter.BarAt(new Tick(span.End.Value - 1)).Number - meter.BarAt(span.Onset).Number + 1,
            meter.SignatureAt(span.Onset).Numerator,
            spreads,
            changes);
    }

    /// <summary>The longest run of three or more bass notes on one pitch that lasts at least three quarters (<c>TicksPerQuarter * 3</c>), or null.</summary>
    private static Note[]? Pedal(IReadOnlyList<Note> bass)
    {
        Note[]? best = null;
        int start = 0;
        for (int i = 1; i <= bass.Count; i++)
        {
            if (i < bass.Count && bass[i].Pitch == bass[start].Pitch)
            {
                continue;
            }

            Note[] run = [.. bass.Skip(start).Take(i - start)];
            long length = run.Length == 0 ? 0 : run[^1].Span.End.Value - run[0].Span.Onset.Value;
            if (run.Length >= 3 && length >= CanonicalTime.TicksPerQuarter * 3 && (best is null || run.Length > best.Length))
            {
                best = run;
            }

            start = i;
        }

        return best;
    }

    /// <summary>The key's scale as pitch classes: major, or natural minor with its leading tone.</summary>
    private static int[] Scale(MusicalKey key)
    {
        int[] steps = key.Mode == KeyMode.Major ? [0, 2, 4, 5, 7, 9, 11] : [0, 2, 3, 5, 7, 8, 10, 11];
        return [.. steps.Select(step => (key.TonicPitchClass + step) % 12)];
    }

    private static ChordSpan Close(Segment segment, Note[] notes)
    {
        (ChordLabel Chord, long Score)[] ranked = Rank(segment);
        long best = ranked[0].Score;
        long second = ranked.Length > 1 ? ranked[1].Score : best - (100 * segment.Total);
        int confidence = (int)Math.Clamp(50 + ((best - second) / Math.Max(1, segment.Total)), 0, 99);
        ChordLabel[] alternatives = [.. ranked.Skip(1).TakeWhile(entry => best - entry.Score <= AlternativeMargin * segment.Total).Take(2).Select(static entry => entry.Chord)];
        var span = TickSpan.FromBounds(new Tick(segment.From), new Tick(segment.To));
        string[] ids = [.. notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End).Select(static note => note.Id)];
        return new ChordSpan(span, ranked[0].Chord, new Pitch(segment.Bass), confidence, alternatives, ids);
    }

    private readonly record struct Reading(ChordLabel Chord, long Score);

    private static Reading? Best(Segment segment)
    {
        if (segment.Distinct < 2)
        {
            return null;
        }

        (ChordLabel chord, long score) = Rank(segment)[0];
        return new Reading(chord, score);
    }

    /// <summary>
    /// Every root and quality, best first; ties go to the earlier quality, then the lower root. A bar of one figure
    /// (<see cref="Segment.Figure"/>) ranks only the chords that hold every tone of it, where one does.
    /// </summary>
    private static (ChordLabel Chord, long Score)[] Rank(Segment segment)
    {
        ChordLabel[] chords = [.. s_qualities.SelectMany(quality => Enumerable.Range(0, 12).Select(root => new ChordLabel(root, quality)))];
        ChordLabel[] holding = segment.Figure ? [.. chords.Where(chord => segment.PitchClasses.All(chord.Contains))] : [];
        return [.. (holding.Length > 0 ? holding : chords)
            .Select(chord => (Chord: chord, Score: Score(chord, segment)))
            .OrderByDescending(static entry => entry.Score)
            .ThenBy(static entry => entry.Chord.Quality)
            .ThenBy(static entry => entry.Chord.Root)];
    }

    /// <summary>A chord's fit to the weights, in hundredths of a tick.</summary>
    private static long Score(ChordLabel chord, Segment segment)
    {
        long total = segment.Total;
        long inside = 0;
        int missing = 0;
        foreach (int tone in chord.PitchClasses)
        {
            inside += segment.Weights[tone];
            missing += segment.Weights[tone] == 0 ? 1 : 0;
        }

        // Any two tones of an augmented or a suspended chord are a third, a sixth, a fourth or a fifth of a plainer one, so
        // it is read only when all its tones sound: D and B♭ are B♭ without its fifth, not D+ without its third (E-hmap-5).
        if (missing > 0 && chord.Quality is ChordQuality.Augmented or ChordQuality.Suspended4)
        {
            return long.MinValue / 2;
        }

        long outside = total - inside;
        long cost = chord.Quality switch
        {
            ChordQuality.Major or ChordQuality.Minor => 0,
            ChordQuality.Dominant7 => 4,
            ChordQuality.Diminished => 5,
            ChordQuality.Minor7 => 6,
            _ => 8,
        };
        return (100 * inside) - (60 * outside) - (20 * total * missing)
            - (segment.Weights[chord.Root] == 0 ? 25 * total : 0)
            + (segment.Bass % 12 == chord.Root ? 25 * total : 0)
            + (segment.Scale.Length > 0 && chord.PitchClasses.All(segment.Scale.Contains) ? 6 * total : 0)
            - (cost * total);
    }

    /// <summary>The pitch classes sounding in a stretch, weighed by ticks, and the lowest note where it starts.</summary>
    private sealed class Segment
    {
        private Segment(long from, long to, long[] weights, int bass, bool together, int[] scale, bool figure = false)
        {
            From = from;
            To = to;
            Weights = weights;
            Bass = bass;
            Together = together;
            Scale = scale;
            Figure = figure;
        }

        public long From { get; }

        public long To { get; }

        public long[] Weights { get; }

        /// <summary>The MIDI number of the lowest note sounding where the stretch starts, or else the lowest in it.</summary>
        public int Bass { get; }

        /// <summary>Whether notes sound together here, or a note other than the melody's sounds: only then is there a chord to read.</summary>
        public bool Together { get; }

        /// <summary>The key's scale, or empty.</summary>
        public int[] Scale { get; }

        /// <summary>A bar that plays one figure twice: every tone of it is a chord tone (<see cref="RepeatsOneFigure"/>).</summary>
        public bool Figure { get; }

        public long Total => Weights.Sum();

        public int Distinct => Weights.Count(static weight => weight > 0);

        public IEnumerable<int> PitchClasses => Enumerable.Range(0, 12).Where(pc => Weights[pc] > 0);

        /// <summary>Exactly two pitch classes sound, a semitone apart.</summary>
        public bool IsNeighbourPair => Distinct == 2 && PitchClasses.ToArray() is [int low, int high] && (high - low == 1 || high - low == 11);

        public static Segment Of(Note[] notes, long from, long to, IReadOnlySet<string> lineOnly, int[] scale, bool figure)
        {
            var weights = new long[12];
            int bass = int.MaxValue;
            int lowestAtStart = int.MaxValue;
            bool together = false;
            var sounding = new List<Note>();
            foreach (Note note in notes)
            {
                long overlap = Math.Min(note.Span.End.Value, to) - Math.Max(note.Span.Onset.Value, from);
                if (overlap <= 0)
                {
                    continue;
                }

                together |= !lineOnly.Contains(note.Id) || sounding.Any(other => other.Span.End > note.Span.Onset && other.Span.Onset < note.Span.End);
                sounding.Add(note);

                weights[note.Pitch.PitchClass] += overlap;
                bass = Math.Min(bass, note.Pitch.MidiNumber);
                if (note.Span.Onset.Value <= from)
                {
                    lowestAtStart = Math.Min(lowestAtStart, note.Pitch.MidiNumber);
                }
            }

            return new Segment(from, to, weights, lowestAtStart != int.MaxValue ? lowestAtStart : bass == int.MaxValue ? 0 : bass, together, scale, figure);
        }

        /// <summary>This stretch lasting to the end of <paramref name="next"/>, with its own weights: a neighbour note's turn passed over.</summary>
        public Segment Through(Segment next) => new(From, next.To, Weights, Bass, Together, Scale);

        /// <summary>This stretch and the next one after it, with this one's bass; a figure still where both are.</summary>
        public Segment With(Segment next) => new(From, next.To, [.. Weights.Zip(next.Weights, static (a, b) => a + b)], Bass, Together || next.Together, Scale, Figure && next.Figure);
    }
}