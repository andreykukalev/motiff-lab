using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The scheme's stretch, its nodes, steps, bars in order and descent (<see cref="HarmonyMap"/>).</summary>
internal sealed partial record HarmonyMap
{
    /// <summary>A stretch with this many chords or more and at most <see cref="FewestReturns"/> returns to one is a descent.</summary>
    public const int DescentChords = 4;

    /// <summary>The most returns to an earlier chord a descent makes, the last arrival home aside.</summary>
    public const int FewestReturns = 1;

    /// <summary>A node while the stretch is read: its entry, the chord as the scheme names it (<see cref="Names"/>), its triad, and the lane's first bar of it.</summary>
    private sealed record Node(MapChord Chord, ProgressionChord Named, ChordLabel Triad, DnaChord First);

    /// <summary>
    /// How the scheme names the chords of a stretch (the lead's decision on the 1.19 review): as a move names them
    /// (<see cref="ChordProgressions.Named(DnaChord)"/>), but a dominant seventh whose plain triad the stretch also holds
    /// clear, on the same root in the same key and doing the same there (the same function, the tonic, subdominant or
    /// dominant), is one node with it, named by the triad: G and G7 «G», E and E7 where both are the dominant. C7 (I7, no
    /// function) stays apart from C, D7 from Dm, and Chopin's C and C7/B♭ (VI and VI7, no function) stay two steps of his
    /// descent. The scheme's alone, passed to the chains (<see cref="ChordProgressions.Chains"/>): the progressions, the
    /// returns, «Сам»'s hints and the assistant's digest keep the move's names.
    /// </summary>
    private sealed class Names(IEnumerable<DnaChord> lane)
    {
        private readonly HashSet<(int Root, MusicalKey Key)> _plain = [.. lane
            .Where(static chord => chord.Clear && ChordProgressions.Triad(chord.Chord).Quality == ChordQuality.Major)
            .Select(static chord => (chord.Chord.Root, chord.Key))];

        /// <summary>The chord's triad as the scheme names it.</summary>
        public ChordLabel Triad(DnaChord chord)
        {
            ChordLabel triad = ChordProgressions.Triad(chord.Chord);
            ChordLabel plain = triad with { Quality = ChordQuality.Major };
            HarmonicFunction function = HarmonyAnalyzer.FunctionOf(triad, chord.Key);
            return triad.Quality == ChordQuality.Dominant7 && function != HarmonicFunction.None && _plain.Contains((triad.Root, chord.Key))
                && HarmonyAnalyzer.FunctionOf(plain, chord.Key) == function ? plain : triad;
        }

        /// <summary>The chord as the scheme names it: its symbol, step and function.</summary>
        public ProgressionChord Named(DnaChord chord) => ChordProgressions.Named(chord, Triad(chord));
    }

    /// <summary>
    /// One stretch read: its nodes, steps and moves, or a later same section's own bars over the first one's scheme
    /// (<paramref name="same"/>), when it is clear itself and that scheme holds every clear chord of it (E-hmap-6).
    /// </summary>
    private static HarmonyStretch Stretch(PieceDna dna, Part part, HarmonyStretch? same, Note[] left, Words w)
    {
        // The stretch's key is the key lane's at its start; each chord's degree, function and zone are its own bar's key's.
        MusicalKey key = (dna.Keys.LastOrDefault(lane => lane.Span.Onset <= part.Span.Onset) ?? dna.Keys[0]).Key;
        DnaChord[] lane = [.. dna.Harmony.Where(chord => chord.Bar >= part.FirstBar && chord.Bar <= part.LastBar)];
        var names = new Names(lane);
        List<List<ChordProgressions.Link>> chains = ChordProgressions.Chains(dna, part.FirstBar, part.LastBar, names.Named);
        List<Node> nodes = Nodes(dna, lane, names, w);
        StretchKind kind = Shape(part, lane, nodes, chains);
        (same, Names shownNames) = Shared(dna, same, kind, lane, names);

        // An unclear stretch shows no scheme: no steps or moves; its clear chords stay nodes, so its bars name them (E-hmap-7).
        List<MapStep> steps = [];
        List<MapMove> moves = [];
        if (kind != StretchKind.Unclear)
        {
            (moves, steps) = Moves(dna, part, nodes, Steps(chains, nodes), left, key, names, w);
        }

        nodes = [.. nodes.Select(node => node with { Chord = node.Chord with { Pull = PullOf(node, nodes, steps) } })];
        IReadOnlyList<MapChord> shown = same?.Chords ?? [.. nodes.Select(static node => node.Chord)];
        List<MapBead> descent = kind == StretchKind.Descent ? Descent(dna, lane, shown, shownNames) : [];
        string lead = Lead(part, kind, nodes, chains, moves, descent, key, w);
        bool own = same is null;
        return new HarmonyStretch(
            part.Id,
            part.Section?.Id,
            part.Label,
            same?.Id,
            part.Span,
            part.FirstBar,
            part.LastBar,
            lead,
            kind,
            key.NameIn(w),
            own ? shown : [],
            own ? steps : [],
            own ? moves : [],
            Order(dna, part, lane, shown, shownNames),
            descent);
    }

    /// <summary>
    /// The stretch whose scheme a later same section shows, and the names its bars are read by there: <paramref name="same"/>
    /// when this one is clear and every clear chord of it is a node of that scheme, named with the first one's chords and
    /// its own together (so its G7 finds the first one's «G»); else none, and its own names (E-hmap-6).
    /// </summary>
    private static (HarmonyStretch? Same, Names Names) Shared(PieceDna dna, HarmonyStretch? same, StretchKind kind, DnaChord[] lane, Names names)
    {
        if (same is null || kind == StretchKind.Unclear)
        {
            return (null, names);
        }

        var together = new Names([.. dna.Harmony.Where(chord => chord.Bar >= same.FirstBar && chord.Bar <= same.LastBar), .. lane]);
        return lane.Any(chord => chord.Clear && Shown(same.Chords, together.Named(chord)) is null) ? (null, names) : (same, together);
    }

    /// <summary>
    /// What the stretch's scheme draws: only the line when more than half its bars hold an unsure chord (plan default 5; a
    /// bar of a melody alone is not unsure, E-hmap-7), beads when it goes through <see cref="DescentChords"/> chords or
    /// more and hardly comes back (E-hmap-12), else the web.
    /// </summary>
    private static StretchKind Shape(Part part, DnaChord[] lane, List<Node> nodes, List<List<ChordProgressions.Link>> chains) =>
        lane.Count(static chord => !chord.Clear) * 2 > part.LastBar - part.FirstBar + 1 ? StretchKind.Unclear
            : nodes.Count >= DescentChords && Returns(chains) <= FewestReturns ? StretchKind.Descent
            : StretchKind.Web;

    /// <summary>The stretch's clear chords as nodes, in the order first heard, each with its forms most held first.</summary>
    private static List<Node> Nodes(PieceDna dna, DnaChord[] lane, Names names, Words w)
    {
        var nodes = new List<Node>();
        foreach (IGrouping<ProgressionChord, DnaChord> group in lane.Where(static chord => chord.Clear).GroupBy(names.Named))
        {
            DnaChord first = group.First();
            ChordLabel triad = names.Triad(first);
            IGrouping<string, DnaChord>[] forms = [.. group.GroupBy(static chord => chord.Symbol, StringComparer.Ordinal).OrderByDescending(static form => form.Count()).ThenBy(static form => form.First().Bar)];
            var chord = new MapChord(
                $"c{nodes.Count + 1}",
                group.Key.Symbol,
                [.. forms.Select(static form => form.Key)],
                [.. forms.Select(static form => Voicing(form.First()))],
                Name(triad, first.Key, w),
                group.Key.Degree,
                group.Key.Function,
                group.Key.Function switch
                {
                    HarmonicFunction.Tonic => ChordZone.Home,
                    HarmonicFunction.Dominant => ChordZone.Tension,
                    _ => ChordZone.Aside,
                },
                null,
                group.Count(),
                new ProgressionPassage(first.Bar, first.Bar, ChordProgressions.Span(dna, first.Bar, first.Bar)),
                [.. ChordReference.Close(triad.SpelledIn(first.Key)[0], triad.Type, 0).Select(static tone => tone.Midi)],
                triad,
                first.Key);
            nodes.Add(new Node(chord, group.Key, triad, first));
        }

        return nodes;
    }

    /// <summary>A form of a chord in close position around middle C, from its bass (its root where the bass is no chord tone).</summary>
    internal static IReadOnlyList<int> Voicing(DnaChord form) =>
        [.. ChordReference.Close(form.Chord.SpelledIn(form.Key)[0], form.Chord.Type, Math.Max(0, form.Chord.Position(form.Bass.PitchClass))).Select(static tone => tone.Midi)];

    /// <summary>How many times the chains come back to a chord heard before in the stretch, an arrival home at the very end aside.</summary>
    private static int Returns(List<List<ChordProgressions.Link>> chains)
    {
        ChordProgressions.Link[] links = [.. chains.SelectMany(static chain => chain)];
        var heard = new HashSet<ProgressionChord>();
        int returns = 0;
        for (int i = 0; i < links.Length; i++)
        {
            bool home = i == links.Length - 1 && links[i].Chord.Function == HarmonicFunction.Tonic;
            if (!heard.Add(links[i].Chord) && !home)
            {
                returns++;
            }
        }

        return returns;
    }

    /// <summary>Each pair of neighbours in the chains once, with how often it is heard, in the order first heard.</summary>
    private static List<MapStep> Steps(List<List<ChordProgressions.Link>> chains, List<Node> nodes)
    {
        var steps = new List<MapStep>();
        foreach (List<ChordProgressions.Link> chain in chains)
        {
            for (int i = 1; i < chain.Count; i++)
            {
                string from = IdOf(nodes, chain[i - 1].Chord);
                string to = IdOf(nodes, chain[i].Chord);
                int at = steps.FindIndex(step => step.From == from && step.To == to);
                if (at < 0)
                {
                    steps.Add(new MapStep(from, to, 1, null));
                }
                else
                {
                    steps[at] = steps[at] with { Count = steps[at].Count + 1 };
                }
            }
        }

        return steps;
    }

    private static string IdOf(List<Node> nodes, ProgressionChord chord) => nodes.First(node => node.Named == chord).Chord.Id;

    /// <summary>
    /// For a secondary dominant, the chord one of its steps leads it to (<see cref="HarmonyAnalyzer.IsSecondaryDominant"/>),
    /// read in the key of the chord's own bars as its zone is (E-hmap-15); null otherwise.
    /// </summary>
    private static string? PullOf(Node node, List<Node> nodes, List<MapStep> steps) =>
        steps.Where(step => step.From == node.Chord.Id)
            .Select(step => nodes.First(other => other.Chord.Id == step.To))
            .FirstOrDefault(target => HarmonyAnalyzer.IsSecondaryDominant(node.Triad, target.Triad, node.First.Key))?.Chord.Symbol;

    /// <summary>«По порядку»: each bar's node (the shown scheme's), unsure where its chord is, and the close it ends on.</summary>
    private static List<MapBar> Order(PieceDna dna, Part part, DnaChord[] lane, IReadOnlyList<MapChord> shown, Names names) =>
        [.. Enumerable.Range(part.FirstBar, part.LastBar - part.FirstBar + 1).Select(bar =>
        {
            DnaChord? chord = lane.FirstOrDefault(chord => chord.Bar == bar);
            return new MapBar(bar, chord is { Clear: true } ? Shown(shown, names.Named(chord)) : null, chord is { Clear: false }, dna.Cadences.FirstOrDefault(cadence => cadence.Bar == bar)?.Kind);
        })];

    /// <summary>The shown scheme's node of a chord as the scheme names it, null where that scheme has none.</summary>
    private static string? Shown(IReadOnlyList<MapChord> shown, ProgressionChord named) =>
        shown.FirstOrDefault(node => node.Symbol == named.Symbol && node.Degree == named.Degree)?.Id;

    /// <summary>The descent's beads: each change of the lane's chord in turn, named where clear, at its bass and its bar.</summary>
    private static List<MapBead> Descent(PieceDna dna, DnaChord[] lane, IReadOnlyList<MapChord> shown, Names names)
    {
        var beads = new List<MapBead>();
        DnaChord? before = null;
        foreach (DnaChord chord in lane)
        {
            if (before is not null && before.Bar == chord.Bar - 1 && before.Symbol == chord.Symbol && before.Clear == chord.Clear)
            {
                before = chord;
                continue;
            }

            beads.Add(new MapBead(chord.Clear ? Shown(shown, names.Named(chord)) : null, chord.Clear ? chord.Symbol : null, chord.Bass.MidiNumber, dna.BarStarts[chord.Bar - dna.FirstBar], !chord.Clear));
            before = chord;
        }

        return beads;
    }
}