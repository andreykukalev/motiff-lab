using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>How a stretch of the harmony scheme is drawn.</summary>
internal enum StretchKind
{
    /// <summary>Chords that come back: nodes and the steps between them.</summary>
    Web,

    /// <summary>Chords heard one after another that hardly come back: a descent of beads (plan answer 6).</summary>
    Descent,

    /// <summary>More than half its bars read unsure: no scheme, a line and the way to the notes.</summary>
    Unclear,
}

/// <summary>Where a chord stands in the stretch's key (plan default 2): the tonic home, the dominant in tension, the rest aside.</summary>
internal enum ChordZone
{
    Home,
    Aside,
    Tension,
}

/// <summary>What a move of the scheme does, checked in this order (<see cref="HarmonyMap"/>, plan item 3).</summary>
internal enum MoveKind
{
    /// <summary>From a minor chord through its relative major and back: «Через мажор и обратно».</summary>
    MajorAndBack,

    /// <summary>From a chord through two or more others, the dominant among them, back to it: «Круг через соль».</summary>
    CircleThrough,

    /// <summary>To one other chord and back: «Уйти и вернуться» (i–V–i, i–VI–i, I–vi–I).</summary>
    AwayAndBack,

    /// <summary>
    /// A path that never comes back to a chord, each chord to the next by one note a semitone, the others held: «Аккорд
    /// сползает по одной ноте» (Chopin's op. 28/4).
    /// </summary>
    Slide,

    /// <summary>Arriving at the tonic from elsewhere: «Домой».</summary>
    Home,

    /// <summary>Any other path heard again: named by its chords.</summary>
    Plain,
}

/// <summary>A node of the scheme: one chord of the stretch with its forms (C, C/E, Cmaj7 are one node), heard clear.</summary>
/// <param name="Symbol">As the scheme names it: as a move does (<see cref="ChordProgressions.Named(DnaChord)"/>), "Am", "E7", but G7 one node with G where the stretch holds both doing the same.</param>
/// <param name="Variants">The forms the harmony lane spells it in, the most held first: "Am", "Am/C".</param>
/// <param name="Voicings">Each variant in close position around middle C, from its bass up, as MIDI numbers.</param>
/// <param name="Name">In words: «ля минор», "E major".</param>
/// <param name="Pull">For a secondary dominant, the symbol of the chord it leads to; null otherwise.</param>
/// <param name="Bars">The bars it holds: its weight.</param>
/// <param name="First">The first bar it is heard in.</param>
/// <param name="Voicing">The chord in root position around middle C, as MIDI numbers.</param>
/// <param name="Triad">The chord <paramref name="Symbol"/> names, for the app's one chord card (dna's "card").</param>
/// <param name="Key">The key of the bar it is first heard in, which its degree, function and zone are read in.</param>
internal sealed record MapChord(
    string Id,
    string Symbol,
    IReadOnlyList<string> Variants,
    IReadOnlyList<IReadOnlyList<int>> Voicings,
    string Name,
    string Degree,
    HarmonicFunction Function,
    ChordZone Zone,
    string? Pull,
    int Bars,
    ProgressionPassage First,
    IReadOnlyList<int> Voicing,
    ChordLabel Triad,
    MusicalKey Key);

/// <summary>Neighbours in time: how often <paramref name="From"/> goes to <paramref name="To"/>, and the move the step belongs to.</summary>
internal sealed record MapStep(string From, string To, int Count, string? Move);

/// <summary>A path of the scheme heard again, with what it is, how the hand plays it and where it is heard.</summary>
/// <param name="Terms">"Am → E → Am · tonic → dominant → tonic".</param>
/// <param name="Hand">One voicing per chord, MIDI numbers from the lowest (plan default 3).</param>
/// <param name="HandWritten">The left hand's block chords as written, rather than voicings the app composed.</param>
/// <param name="Passages">Every place in the stretch, the first the one heard.</param>
/// <param name="Mei">The hand's voicings engraved, a bar each (<see cref="ReferenceScore"/>).</param>
internal sealed record MapMove(
    string Id,
    string Name,
    MoveKind Kind,
    IReadOnlyList<string> Chords,
    string Terms,
    IReadOnlyList<IReadOnlyList<int>> Hand,
    bool HandWritten,
    string HandWords,
    string Where,
    IReadOnlyList<ProgressionPassage> Passages,
    string Mei);

/// <summary>A bar of «По порядку»: its node, or none (a melody alone, or an unsure chord), and the close it ends on.</summary>
internal sealed record MapBar(int Bar, string? Chord, bool Unsure, CloseKind? Close);

/// <summary>A bead of a descent: each chord change in turn, named only where clear, at the height of its bass.</summary>
internal sealed record MapBead(string? Chord, string? Symbol, int Low, long At, bool Unsure);

/// <summary>One stretch of the scheme: a section of the form, or a part of a long one, or the whole piece without a form.</summary>
/// <param name="Section">The form section's id; null without a form.</param>
/// <param name="Label">The section's letter, "A · 2" for a part of a long one; empty without a form.</param>
/// <param name="SameAs">The stretch whose scheme this one shows, a section with the same letter; null for its own.</param>
/// <param name="Key">The stretch's key in words: the key lane's at its start (each chord's degree, function and zone are its own bar's key's).</param>
internal sealed record HarmonyStretch(
    string Id,
    string? Section,
    string Label,
    string? SameAs,
    TickSpan Span,
    int FirstBar,
    int LastBar,
    string Lead,
    StretchKind Kind,
    string Key,
    IReadOnlyList<MapChord> Chords,
    IReadOnlyList<MapStep> Steps,
    IReadOnlyList<MapMove> Moves,
    IReadOnlyList<MapBar> Order,
    IReadOnlyList<MapBead> Descent);

/// <summary>
/// The harmony scheme of the piece map (v1.19 «Схема гармонии», plan items 2 and 3): for each section of the form, its
/// chords as nodes in three zones, the steps between neighbours with how often each is heard, the moves heard again with
/// their hand and words, the bars in order and one sentence on how the stretch moves. Read from the map's harmony lane
/// alone (a chord a bar, <see cref="PieceDna.Harmony"/>), its chains and successions (<see cref="ChordProgressions"/>), its
/// closes and keys; the notes only for the left hand's written block chords. Inferred throughout; pure.
/// </summary>
/// <remarks>
/// A section longer than <see cref="LongBars"/> bars AND with more than <see cref="ManyChords"/> chords is cut at its closes
/// home (a full close, or a clear tonic in root position after a clear dominant), each part at least <see cref="FewestBars"/>
/// bars (lead decision 10: «and», not the plan's «or», so Für Elise's A of 23 bars and three chords stays whole). A later
/// section with the same letter as an earlier one shows that one's scheme where it holds its chords (<see cref="HarmonyStretch.SameAs"/>).
/// </remarks>
internal sealed partial record HarmonyMap(DnaStatus Status, IReadOnlyList<HarmonyStretch> Stretches)
{
    /// <summary>A section this long or shorter keeps one scheme, however many chords it holds.</summary>
    public const int LongBars = 16;

    /// <summary>A long section with more chords than this is cut at its closes home.</summary>
    public const int ManyChords = 8;

    /// <summary>The fewest bars of a part of a cut section.</summary>
    public const int FewestBars = 8;

    /// <summary>The map's scheme: none (<see cref="DnaStatus.NotYet"/>) without a harmony lane.</summary>
    public static HarmonyMap Of(PieceDna dna, IReadOnlyList<Note> notes, Words w)
    {
        ArgumentNullException.ThrowIfNull(dna);
        ArgumentNullException.ThrowIfNull(notes);
        // No chords to draw (a single line, no notes) or no key to place them in: no scheme (E-hmap-10).
        if (dna.Harmony.Count == 0 || dna.Keys.Count == 0)
        {
            return new HarmonyMap(DnaStatus.NotYet, []);
        }

        IReadOnlyDictionary<string, Hand> hands = StaffHands.Of(notes);
        Note[] left = [.. notes.Where(note => hands.GetValueOrDefault(note.Id) == Hand.Left)];
        var stretches = new List<HarmonyStretch>();
        foreach (Part part in Parts(dna))
        {
            // A later section with the same letter may show the scheme of the first one of it that draws one (E-hmap-6).
            HarmonyStretch? same = part.Label.Length == 0 ? null
                : stretches.FirstOrDefault(stretch => stretch.Label == part.Label && stretch is { SameAs: null, Kind: not StretchKind.Unclear });
            stretches.Add(Stretch(dna, part, same, left, w));
        }

        return new HarmonyMap(stretches.Any(static stretch => stretch.Kind == StretchKind.Unclear) ? DnaStatus.Partial : DnaStatus.Ready, stretches);
    }

    /// <summary>A stretch before it is read: its id, section, label, bars and span.</summary>
    private sealed record Part(string Id, DnaSection? Section, string Label, int FirstBar, int LastBar, TickSpan Span);

    /// <summary>The stretches: each section, a long one cut at its closes home; the whole piece without a form.</summary>
    private static List<Part> Parts(PieceDna dna)
    {
        if (dna.Form.Count == 0)
        {
            // Without a form the whole piece is one stretch, said as «Пьеса» (E-hmap-9).
            return [new Part("h1", null, "", dna.FirstBar, dna.LastBar, ChordProgressions.Span(dna, dna.FirstBar, dna.LastBar))];
        }

        var parts = new List<Part>();
        foreach (DnaSection section in dna.Form)
        {
            int[] ends = [.. Cuts(dna, section.FirstBar, section.LastBar), section.LastBar];
            int first = section.FirstBar;
            for (int i = 0; i < ends.Length; i++)
            {
                Tick onset = i == 0 ? section.Span.Onset : new Tick(dna.BarStarts[first - dna.FirstBar]);
                Tick end = i == ends.Length - 1 ? section.Span.End : new Tick(dna.BarStarts[ends[i] - dna.FirstBar + 1]);
                string label = ends.Length == 1 ? section.Label : $"{section.Label} · {i + 1}";
                parts.Add(new Part($"h{parts.Count + 1}", section, label, first, ends[i], TickSpan.FromBounds(onset, end)));
                first = ends[i] + 1;
            }
        }

        return parts;
    }

    /// <summary>
    /// Where a long section with many chords is cut: after each close home that leaves <see cref="FewestBars"/> bars or more
    /// on both sides. None for a section that keeps one scheme, or one with no such close (E-hmap-8).
    /// </summary>
    private static int[] Cuts(PieceDna dna, int firstBar, int lastBar)
    {
        DnaChord[] chords = [.. dna.Harmony.Where(chord => chord.Bar >= firstBar && chord.Bar <= lastBar)];
        if (lastBar - firstBar + 1 <= LongBars || chords.Where(static chord => chord.Clear).Select(new Names(chords).Named).Distinct().Count() <= ManyChords)
        {
            return [];
        }

        var cuts = new List<int>();
        int from = firstBar;
        foreach (DnaChord chord in chords.Where(chord => IsHome(dna, chord)))
        {
            if (chord.Bar - from + 1 >= FewestBars && lastBar - chord.Bar >= FewestBars)
            {
                cuts.Add(chord.Bar);
                from = chord.Bar + 1;
            }
        }

        return [.. cuts];
    }

    /// <summary>
    /// A close home: a clear tonic in root position on a full close, or after a clear chord it closes on authentically
    /// (<see cref="HarmonyAnalyzer.CadenceOf"/>: a dominant, V or vii°, to the tonic in the chord's key).
    /// </summary>
    private static bool IsHome(PieceDna dna, DnaChord chord) =>
        chord is { Clear: true, Function: HarmonicFunction.Tonic }
        && chord.Chord.Position(chord.Bass.PitchClass) == 0
        && (dna.Cadences.Any(cadence => cadence.Bar == chord.Bar && cadence.Kind == CloseKind.Full)
            || (dna.Harmony.FirstOrDefault(before => before.Bar == chord.Bar - 1) is { Clear: true } before
                && HarmonyAnalyzer.CadenceOf([before.Chord, chord.Chord], chord.Key) == Cadence.Authentic));
}