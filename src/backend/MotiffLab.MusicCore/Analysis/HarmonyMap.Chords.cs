using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The scheme's stretch, its nodes, steps, bars in order and descent (<see cref="HarmonyMap"/>).</summary>
internal sealed partial record HarmonyMap
{
    /// <summary>A stretch with this many chords or more and at most <see cref="FewestReturns"/> returns to one is a descent.</summary>
    public const int DescentChords = 4;

    /// <summary>The most returns to an earlier chord a descent makes, the last arrival home aside.</summary>
    public const int FewestReturns = 1;

    /// <summary>A node while the stretch is read: its entry, the chord as a move names it, and the lane's first bar of it.</summary>
    private sealed record Node(MapChord Chord, ProgressionChord Named, DnaChord First)
    {
        /// <summary>The node's chord as a move names it: its triad, a dominant or diminished seventh kept.</summary>
        public ChordLabel Triad => ChordProgressions.Triad(First.Chord);
    }

    /// <summary>
    /// One stretch read: its nodes, steps and moves, or a later same section's own bars over the first one's scheme
    /// (<paramref name="same"/>), when it is clear itself and that scheme holds every clear chord of it (E-hmap-6).
    /// </summary>
    private static HarmonyStretch Stretch(PieceDna dna, Part part, HarmonyStretch? same, Note[] left, Words w)
    {
        // The stretch's key is the key lane's at its start; each chord's degree, function and zone are its own bar's key's.
        MusicalKey key = (dna.Keys.LastOrDefault(lane => lane.Span.Onset <= part.Span.Onset) ?? dna.Keys[0]).Key;
        List<List<ChordProgressions.Link>> chains = ChordProgressions.Chains(dna, part.FirstBar, part.LastBar);
        DnaChord[] lane = [.. dna.Harmony.Where(chord => chord.Bar >= part.FirstBar && chord.Bar <= part.LastBar)];
        List<Node> nodes = Nodes(dna, lane, w);
        StretchKind kind = Shape(part, lane, nodes, chains);
        if (same is not null && (kind == StretchKind.Unclear || lane.Any(chord => chord.Clear && Shown(same.Chords, chord) is null)))
        {
            same = null;
        }

        // An unclear stretch shows no scheme: no steps or moves; its clear chords stay nodes, so its bars name them (E-hmap-7).
        List<MapStep> steps = [];
        List<MapMove> moves = [];
        if (kind != StretchKind.Unclear)
        {
            (moves, steps) = Moves(dna, part, nodes, Steps(chains, nodes), left, key, w);
        }

        nodes = [.. nodes.Select(node => node with { Chord = node.Chord with { Pull = PullOf(node, nodes, steps, key) } })];
        IReadOnlyList<MapChord> shown = same?.Chords ?? [.. nodes.Select(static node => node.Chord)];
        List<MapBead> descent = kind == StretchKind.Descent ? Descent(dna, lane, shown) : [];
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
            Order(dna, part, lane, shown),
            descent);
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
    private static List<Node> Nodes(PieceDna dna, DnaChord[] lane, Words w)
    {
        var nodes = new List<Node>();
        foreach (IGrouping<ProgressionChord, DnaChord> group in lane.Where(static chord => chord.Clear).GroupBy(ChordProgressions.Named))
        {
            DnaChord first = group.First();
            ChordLabel triad = ChordProgressions.Triad(first.Chord);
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
                [.. ChordReference.Close(triad.SpelledIn(first.Key)[0], triad.Type, 0).Select(static tone => tone.Midi)]);
            nodes.Add(new Node(chord, group.Key, first));
        }

        return nodes;
    }

    /// <summary>A form of a chord in close position around middle C, from its bass (its root where the bass is no chord tone).</summary>
    private static IReadOnlyList<int> Voicing(DnaChord form) =>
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

    /// <summary>For a secondary dominant, the chord one of its steps leads it to (<see cref="HarmonyAnalyzer.IsSecondaryDominant"/>); null otherwise.</summary>
    private static string? PullOf(Node node, List<Node> nodes, List<MapStep> steps, MusicalKey key) =>
        steps.Where(step => step.From == node.Chord.Id)
            .Select(step => nodes.First(other => other.Chord.Id == step.To))
            .FirstOrDefault(target => HarmonyAnalyzer.IsSecondaryDominant(node.Triad, target.Triad, key))?.Chord.Symbol;

    /// <summary>«По порядку»: each bar's node (the shown scheme's), unsure where its chord is, and the close it ends on.</summary>
    private static List<MapBar> Order(PieceDna dna, Part part, DnaChord[] lane, IReadOnlyList<MapChord> shown) =>
        [.. Enumerable.Range(part.FirstBar, part.LastBar - part.FirstBar + 1).Select(bar =>
        {
            DnaChord? chord = lane.FirstOrDefault(chord => chord.Bar == bar);
            return new MapBar(bar, chord is { Clear: true } ? Shown(shown, chord) : null, chord is { Clear: false }, dna.Cadences.FirstOrDefault(cadence => cadence.Bar == bar)?.Kind);
        })];

    /// <summary>The shown scheme's node of a clear chord of the lane, null where that scheme has none.</summary>
    private static string? Shown(IReadOnlyList<MapChord> shown, DnaChord chord)
    {
        ProgressionChord named = ChordProgressions.Named(chord);
        return shown.FirstOrDefault(node => node.Symbol == named.Symbol && node.Degree == named.Degree)?.Id;
    }

    /// <summary>The descent's beads: each change of the lane's chord in turn, named where clear, at its bass and its bar.</summary>
    private static List<MapBead> Descent(PieceDna dna, DnaChord[] lane, IReadOnlyList<MapChord> shown)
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

            beads.Add(new MapBead(chord.Clear ? Shown(shown, chord) : null, chord.Clear ? chord.Symbol : null, chord.Bass.MidiNumber, dna.BarStarts[chord.Bar - dna.FirstBar], !chord.Clear));
            before = chord;
        }

        return beads;
    }
}