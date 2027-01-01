using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A chord of a progression: by its triad as the harmony lane spells it (<see cref="ChordProgressions"/>), without the bass of an inversion, with its step and function.</summary>
public sealed record ProgressionChord(string Symbol, string Degree, HarmonicFunction Function);

/// <summary>One place a progression is heard: from the first bar of its first chord to the last bar of its last.</summary>
public sealed record ProgressionPassage(int FirstBar, int LastBar, TickSpan Span);

/// <summary>A succession of chords heard more than once: its chords, every place it is heard, the form's sections it is heard in.</summary>
/// <param name="Sections">The ids of the form's sections it is heard in, in the form's order; empty without a form.</param>
public sealed record ChordProgression(IReadOnlyList<ProgressionChord> Chords, IReadOnlyList<ProgressionPassage> Passages, IReadOnlyList<string> Sections)
{
    /// <summary>"Am → E → Am".</summary>
    public string Symbols => ChordProgressions.SymbolsOf(Chords);

    /// <summary>"T → D → T" where every chord has a function, else the steps, "V7 → D к iv" (<see cref="ChordProgressions.StepsOf"/>).</summary>
    public string Steps { get; init; } = "";

    /// <summary>
    /// The map's line: "Section A stands on Am → E → Am · T → D → T · 6 times, also in C"; «Раздел A стоит на Am → E → Am ·
    /// T → D → T · 6 раз, ещё в C», or «В разделе C: A7 → Dm · I7 → iv · 2 раза» for one that carries no section.
    /// </summary>
    public string Line { get; init; } = "";

    /// <summary>It comes back to its first chord or ends on the tonic: a motion that closes.</summary>
    internal bool Closes => Chords[^1].Symbol == Chords[0].Symbol || Chords[^1].Function == HarmonicFunction.Tonic;
}

/// <summary>The piece's characteristic progressions and what each section of the form stands on (<see cref="ChordProgressions"/>).</summary>
/// <param name="Piece">At most <see cref="ChordProgressions.Most"/>: the sections' own first, in the form's order, then the others by rank.</param>
/// <param name="Stands">By section id (the whole piece's under "" without a form): the progression covering most of its bars, when it covers a third of them or more.</param>
public sealed record PieceProgressions(IReadOnlyList<ChordProgression> Piece, IReadOnlyDictionary<string, ChordProgression> Stands);

/// <summary>
/// How the harmony moves (v1.15; Andrei 2026-12-07 20:54Z: a chord is heard after the one before it, so a list of chords
/// says little): the successions of two to four chords the harmony lane holds again and again, by section of the form.
/// Each section's bars give a chain of the lane's chords by their triads (a major, minor or half-diminished seventh is its
/// triad, so a neighbour note read as a seventh makes no other chord; a dominant and a diminished seventh keep theirs), a
/// chord held over several bars once; a chord drawn as uncertain or two bars without a chord break the chain (an unclear
/// chord never enters a progression), one bar without a chord is passed over. Every succession of 2–4 chords of a chain is counted where it is heard, and kept when heard twice or more:
/// not a pair said twice over (Am E Am E), not one heard as part of a longer one at least half as often (Am E inside Am E
/// Am), so a progression is named in its longest form. A section stands on the one that covers most of its bars, if a
/// third of them or more; of the rounds of the same chords in turn (Am E Am, E Am E), only one. The piece names at most <see cref="Most"/>: the sections' own, then those that open or close a
/// section or are heard three times or more, those that close, the most heard, the longest, the earliest. Pure.
/// </summary>
internal static class ChordProgressions
{
    /// <summary>The most progressions the map names for the piece.</summary>
    public const int Most = 3;

    private const int Shortest = 2;
    private const int Longest = 4;

    /// <summary>Heard this often, a progression is characteristic even where it neither opens nor closes a section.</summary>
    private const int Often = 3;

    /// <summary>A chord of a chain: as a progression names it, the lane's chord it was read from (its first bar's), its bars, and whether it is its section's first or last.</summary>
    internal sealed record Link(ProgressionChord Chord, DnaChord Source, int FirstBar, int LastBar)
    {
        public bool Opens { get; init; }

        public bool Ends { get; set; }
    }

    private sealed record Heard(int Stretch, int FirstBar, int LastBar, bool OpensOrCloses);

    /// <summary>A succession counted: the links where it was first heard, and every place it is heard.</summary>
    private sealed record Candidate(Link[] Links, List<Heard> Heard)
    {
        public ProgressionChord[] Chords { get; } = [.. Links.Select(static link => link.Chord)];

        public string Key => Of(Chords);
    }

    private readonly record struct Stretch(string Id, string Label, int FirstBar, int LastBar);

    /// <summary>The progressions of <paramref name="dna"/>'s harmony lane, by the sections of its form or over the whole piece without one.</summary>
    public static PieceProgressions Of(PieceDna dna, Words w)
    {
        ArgumentNullException.ThrowIfNull(dna);
        Stretch[] stretches = dna.Form.Count > 0
            ? [.. dna.Form.Select(static section => new Stretch(section.Id, section.Label, section.FirstBar, section.LastBar))]
            : [new Stretch("", "", dna.FirstBar, dna.LastBar)];
        var found = new Dictionary<string, Candidate>(StringComparer.Ordinal);
        for (int i = 0; i < stretches.Length; i++)
        {
            foreach (List<Link> chain in Chains(dna, stretches[i].FirstBar, stretches[i].LastBar))
            {
                Count(chain, i, found);
            }
        }

        Candidate[] kept = Kept(found);
        Dictionary<string, ChordProgression> made = kept.ToDictionary(static candidate => candidate.Key, candidate => Made(candidate, dna, stretches, w), StringComparer.Ordinal);

        var stands = new Dictionary<string, ChordProgression>(StringComparer.Ordinal);
        for (int i = 0; i < stretches.Length; i++)
        {
            if (Stand(kept, i, stretches[i]) is { } stand)
            {
                stands[stretches[i].Id] = made[stand.Key];
            }
        }

        ChordProgression[] own = [.. stretches.Where(stretch => stands.ContainsKey(stretch.Id)).Select(stretch => stands[stretch.Id]).Distinct()];
        IEnumerable<ChordProgression> others = kept
            .Where(candidate => !own.Contains(made[candidate.Key]))
            .OrderByDescending(static candidate => candidate.Heard.Count >= Often || candidate.Heard.Any(static heard => heard.OpensOrCloses))
            .ThenByDescending(candidate => made[candidate.Key].Closes)
            .ThenByDescending(static candidate => candidate.Heard.Count)
            .ThenByDescending(static candidate => candidate.Chords.Length)
            .ThenBy(static candidate => candidate.Heard[0].FirstBar)
            .Select(candidate => made[candidate.Key]);
        ChordProgression[] piece = [.. own.Concat(others).Take(Most)];
        return new PieceProgressions(
            [.. piece.Select(progression => progression with { Line = Line(progression, stretches.Where(stretch => stands.GetValueOrDefault(stretch.Id) == progression).ToArray(), stretches, w) })],
            stands.ToDictionary(static pair => pair.Key, pair => pair.Value with { Line = Line(pair.Value, [.. stretches.Where(stretch => stretch.Id == pair.Key)], stretches, w) }, StringComparer.Ordinal));
    }

    /// <summary>
    /// The successions bars <paramref name="firstBar"/> to <paramref name="lastBar"/> hold again and again, as <see cref="Of"/>
    /// keeps them for a section (v1.19, the harmony scheme's moves, <see cref="HarmonyMap"/>): each with the links where it
    /// is first heard and every place it is heard there, the most heard first, then the longest, then one that sets out from
    /// the tonic, then the earliest. The chords named as <see cref="Chains"/> names them.
    /// </summary>
    internal static IReadOnlyList<(IReadOnlyList<Link> Links, IReadOnlyList<ProgressionPassage> Passages)> Recurring(PieceDna dna, int firstBar, int lastBar, Func<DnaChord, ProgressionChord>? named = null)
    {
        var found = new Dictionary<string, Candidate>(StringComparer.Ordinal);
        foreach (List<Link> chain in Chains(dna, firstBar, lastBar, named))
        {
            Count(chain, 0, found);
        }

        return [.. Kept(found)
            .OrderByDescending(static candidate => candidate.Heard.Count).ThenByDescending(static candidate => candidate.Chords.Length)
            .ThenByDescending(static candidate => candidate.Chords[0].Function == HarmonicFunction.Tonic).ThenBy(static candidate => candidate.Heard[0].FirstBar)
            .Select(candidate => ((IReadOnlyList<Link>)candidate.Links, (IReadOnlyList<ProgressionPassage>)[.. candidate.Heard.Select(heard => new ProgressionPassage(heard.FirstBar, heard.LastBar, Span(dna, heard.FirstBar, heard.LastBar)))]))];
    }

    /// <summary>The places bars <paramref name="firstBar"/> to <paramref name="lastBar"/> hold <paramref name="chords"/> in a row, as the chains link and name them.</summary>
    internal static IReadOnlyList<ProgressionPassage> PlacesOf(PieceDna dna, IReadOnlyList<ProgressionChord> chords, int firstBar, int lastBar, Func<DnaChord, ProgressionChord>? named = null) =>
        [.. Chains(dna, firstBar, lastBar, named).SelectMany(chain => Enumerable.Range(0, Math.Max(0, chain.Count - chords.Count + 1))
            .Where(start => chain.Skip(start).Take(chords.Count).Select(static link => link.Chord).SequenceEqual(chords))
            .Select(start => new ProgressionPassage(chain[start].FirstBar, chain[start + chords.Count - 1].LastBar, Span(dna, chain[start].FirstBar, chain[start + chords.Count - 1].LastBar))))];

    /// <summary>
    /// The successions heard twice or more, each in its longest form (not one heard as part of a longer one at least half
    /// as often), of the rounds of the same chords in turn only one.
    /// </summary>
    private static Candidate[] Kept(Dictionary<string, Candidate> found)
    {
        Candidate[] heard = [.. found.Values.Where(static candidate => candidate.Heard.Count >= 2)];
        Candidate[] longest = [.. heard.Where(candidate => !heard.Any(longer => longer.Chords.Length > candidate.Chords.Length
            && Within(candidate.Chords, longer.Chords) && 2 * longer.Heard.Count >= candidate.Heard.Count))];
        return [.. longest.Where(candidate => Round(candidate) is not { } round || longest.Where(other => Round(other) == round)
            .OrderByDescending(static other => other.Chords[^1].Function == HarmonicFunction.Tonic).ThenByDescending(static other => other.Heard.Count).ThenBy(static other => other.Heard[0].FirstBar)
            .First() == candidate)];
    }

    /// <summary>
    /// The chains of bars <paramref name="firstBar"/> to <paramref name="lastBar"/> of the map's harmony lane, in time order:
    /// a link a chord, held over the bars that repeat it; an unclear chord or two bars without one in a row end a chain. The
    /// one chain rule: the progressions read a section's, the harmony's returns a selection's and the whole piece's
    /// (<see cref="HarmonyReturns"/>). Each chord as a move names it (<see cref="Named(DnaChord)"/>), or as
    /// <paramref name="named"/> does: the harmony scheme's own names (<see cref="HarmonyMap"/>).
    /// </summary>
    internal static List<List<Link>> Chains(PieceDna dna, int firstBar, int lastBar, Func<DnaChord, ProgressionChord>? named = null)
    {
        ArgumentNullException.ThrowIfNull(dna);
        named ??= Named;
        Dictionary<int, DnaChord> chords = dna.Harmony.Where(chord => chord.Bar >= firstBar && chord.Bar <= lastBar).ToDictionary(static chord => chord.Bar);
        var chains = new List<List<Link>>();
        var chain = new List<Link>();
        int empty = 0;
        for (int bar = firstBar; bar <= lastBar; bar++)
        {
            DnaChord? chord = chords.GetValueOrDefault(bar);
            empty = chord is null ? empty + 1 : 0;
            if (chord is { Clear: true })
            {
                ProgressionChord link = named(chord);
                if (chain.Count > 0 && chain[^1].Chord.Symbol == link.Symbol && chain[^1].Chord.Degree == link.Degree)
                {
                    chain[^1] = chain[^1] with { LastBar = bar };
                }
                else
                {
                    chain.Add(new Link(link, chord, bar, bar) { Opens = chains.Count == 0 && chain.Count == 0 });
                }

                continue;
            }

            if (chord is not null || empty >= 2)
            {
                Ended(chains, ref chain);
            }
        }

        Ended(chains, ref chain);
        if (chains.Count > 0)
        {
            chains[^1][^1].Ends = true;
        }

        return chains;
    }

    private static void Ended(List<List<Link>> chains, ref List<Link> chain)
    {
        if (chain.Count > 0)
        {
            chains.Add(chain);
            chain = [];
        }
    }

    /// <summary>Every succession of 2–4 links of <paramref name="chain"/> counted where it is heard, a pair said twice over left out.</summary>
    private static void Count(List<Link> chain, int stretch, Dictionary<string, Candidate> found)
    {
        for (int length = Shortest; length <= Longest; length++)
        {
            for (int start = 0; start + length <= chain.Count; start++)
            {
                Link[] links = [.. chain.Skip(start).Take(length)];
                ProgressionChord[] chords = [.. links.Select(static link => link.Chord)];
                if (length == Longest && chords[0] == chords[2] && chords[1] == chords[3])
                {
                    continue;
                }

                string key = Of(chords);
                if (!found.TryGetValue(key, out Candidate? candidate))
                {
                    found[key] = candidate = new Candidate(links, []);
                }

                candidate.Heard.Add(new Heard(stretch, links[0].FirstBar, links[^1].LastBar, links[0].Opens || links[^1].Ends));
            }
        }
    }

    /// <summary>The progression a stretch stands on: of those heard in it, the one whose places cover most of its bars, if a third or more.</summary>
    private static Candidate? Stand(Candidate[] kept, int index, Stretch stretch)
    {
        int bars = stretch.LastBar - stretch.FirstBar + 1;
        return kept
            .Select(candidate => (Candidate: candidate, Covered: candidate.Heard.Where(heard => heard.Stretch == index)
                .SelectMany(static heard => Enumerable.Range(heard.FirstBar, heard.LastBar - heard.FirstBar + 1)).Distinct().Count()))
            .Where(pair => pair.Covered > 0 && pair.Covered * 3 >= bars)
            .OrderByDescending(static pair => pair.Covered)
            .ThenByDescending(static pair => pair.Candidate.Chords[^1].Symbol == pair.Candidate.Chords[0].Symbol || pair.Candidate.Chords[^1].Function == HarmonicFunction.Tonic)
            .ThenByDescending(static pair => pair.Candidate.Heard.Count)
            .ThenByDescending(static pair => pair.Candidate.Chords.Length)
            .ThenBy(static pair => pair.Candidate.Heard[0].FirstBar)
            .Select(static pair => pair.Candidate)
            .FirstOrDefault();
    }

    private static ChordProgression Made(Candidate candidate, PieceDna dna, Stretch[] stretches, Words w) =>
        new(
            candidate.Chords,
            [.. candidate.Heard.Select(heard => new ProgressionPassage(heard.FirstBar, heard.LastBar, Span(dna, heard.FirstBar, heard.LastBar))).Distinct()],
            [.. candidate.Heard.Select(static heard => heard.Stretch).Distinct().Order().Select(index => stretches[index].Id).Where(static id => id.Length > 0)])
        {
            Steps = StepsOf(candidate.Links, w),
        };

    /// <summary>"Am → E → Am": the chords of a move by their symbols.</summary>
    internal static string SymbolsOf(IEnumerable<ProgressionChord> chords) => string.Join(" → ", chords.Select(static chord => chord.Symbol));

    /// <summary>
    /// The steps of a move, the one place that text is built (the map's progressions and the memo, the harmony's returns): "T → D
    /// → T" where every chord has a function, else the steps of the key, a secondary dominant and the chord it leads to said as
    /// one (v1.17 plan item 4г: «I7 → iv» said nothing to a player), «D к iv» ("D of iv"): "A7 → Dm" in A minor reads «D к iv»,
    /// "E7 → A7 → Dm" «V7 → D к iv» (<see cref="HarmonyAnalyzer.IsSecondaryDominant"/>).
    /// </summary>
    internal static string StepsOf(IReadOnlyList<Link> links, Words w)
    {
        ArgumentNullException.ThrowIfNull(links);
        if (links.All(static link => link.Chord.Function != HarmonicFunction.None))
        {
            return string.Join(" → ", links.Select(static link => Letter(link.Chord.Function)));
        }

        var steps = new List<string>();
        for (int i = 0; i < links.Count; i++)
        {
            if (i + 1 < links.Count && links[i].Source.Key == links[i + 1].Source.Key
                && HarmonyAnalyzer.IsSecondaryDominant(Triad(links[i].Source.Chord), Triad(links[i + 1].Source.Chord), links[i].Source.Key))
            {
                steps.Add(w.Say("analysis.chordProgressions.dOf", ("degree", links[i + 1].Chord.Degree)));
                i++;
                continue;
            }

            steps.Add(links[i].Chord.Degree);
        }

        return string.Join(" → ", steps);
    }

    private static string Letter(HarmonicFunction function) => function switch
    {
        HarmonicFunction.Tonic => "T",
        HarmonicFunction.Subdominant => "S",
        _ => "D",
    };

    /// <summary>From the start of bar <paramref name="first"/> to the end of bar <paramref name="last"/>, by the map's bar starts.</summary>
    internal static TickSpan Span(PieceDna dna, int first, int last) =>
        TickSpan.FromBounds(new Tick(dna.BarStarts[first - dna.FirstBar]), new Tick(dna.BarStarts[last - dna.FirstBar + 1]));

    /// <summary>
    /// The line: what it carries, what it is, how often it is heard. A line of the sections that stand on it counts the
    /// places in the sections of their letters and names the others it is heard in («· 6 раз, ещё в C»).
    /// </summary>
    private static string Line(ChordProgression progression, Stretch[] carries, Stretch[] stretches, Words w)
    {
        string[] heard = [.. progression.Sections.Select(id => stretches.First(stretch => stretch.Id == id).Label).Distinct()];
        if (carries.Length == 0)
        {
            string all = w.Say("analysis.chordProgressions.times", ("symbols", progression.Symbols), ("steps", progression.Steps), ("passagesCount", progression.Passages.Count));
            return heard.Length switch
            {
                0 => all,
                1 => w.Say("analysis.chordProgressions.inSection", ("first", heard[0]), ("all", all)),
                _ => w.Say("analysis.chordProgressions.inSections", ("heard", w.Joined(heard)), ("all", all)),
            };
        }

        Stretch[] named = [.. stretches.Where(stretch => carries.Any(carry => carry.Label == stretch.Label))];
        int times = progression.Passages.Count(passage => named.Any(stretch => passage.FirstBar >= stretch.FirstBar && passage.LastBar <= stretch.LastBar));
        string[] carried = [.. carries.Select(static stretch => stretch.Label).Where(static label => label.Length > 0).Distinct()];
        string[] also = [.. heard.Except(carried, StringComparer.Ordinal)];
        string what = w.Say(
            "analysis.chordProgressions.timesAlsoIn", ("symbols", progression.Symbols), ("steps", progression.Steps), ("times", times), ("alsoCountUp", also.Length > 0),
            ("also", also.Length > 0 ? w.Joined(also) : ""));
        return carried.Length == 0 ? w.Say("analysis.chordProgressions.thePieceStandsOn", ("what", what))
            : carried.Length == 1 ? w.Say("analysis.chordProgressions.sectionStandsOn", ("first", carried[0]), ("what", what))
            : w.Say("analysis.chordProgressions.sectionsStandOn", ("carried", w.Joined(carried)), ("what", what));
    }

    /// <summary>
    /// The round a progression of three or four chords makes when it ends on its first (Am E Am, C F G C), as its chords
    /// without the last from the first in order, else null: rounds of the same chords in turn (Am E Am and E Am E, C F G C
    /// and F G C F) say one thing, and the one ending on the tonic, then the most heard, is kept.
    /// </summary>
    private static string? Round(Candidate candidate)
    {
        ProgressionChord[] chords = candidate.Chords;
        if (chords.Length <= Shortest || chords[^1] != chords[0])
        {
            return null;
        }

        string[] turn = [.. chords[..^1].Select(static chord => $"{chord.Symbol}|{chord.Degree}")];
        return Enumerable.Range(0, turn.Length).Select(start => string.Join(" ", turn.Skip(start).Concat(turn.Take(start)))).Order(StringComparer.Ordinal).First();
    }

    /// <summary>
    /// A bar's chord as a progression names it: by its triad, with its symbol, step and function in the key it is spelt
    /// in, without the bass of an inversion; only a dominant and a diminished seventh keep their seventh (Emaj7 is E · V · D).
    /// </summary>
    internal static ProgressionChord Named(DnaChord chord) => Named(chord, Triad(chord.Chord));

    /// <summary>A bar's chord named as <paramref name="triad"/>, its symbol, step and function in the key the chord is spelt in.</summary>
    internal static ProgressionChord Named(DnaChord chord, ChordLabel triad) =>
        new(chord.Own?.SymbolOf(triad) ?? triad.Symbol(chord.Key), HarmonyAnalyzer.Numeral(triad, chord.Key), HarmonyAnalyzer.FunctionOf(triad, chord.Key));

    /// <summary>A chord as a move names it (also the hands' figures, <see cref="HandFigures"/>): its triad, a dominant and a diminished seventh kept.</summary>
    internal static ChordLabel Triad(ChordLabel chord) => chord with
    {
        Quality = chord.Quality switch
        {
            ChordQuality.Major7 => ChordQuality.Major,
            ChordQuality.Minor7 => ChordQuality.Minor,
            ChordQuality.HalfDiminished7 => ChordQuality.Diminished,
            ChordQuality quality => quality,
        },
    };

    private static string Of(IEnumerable<ProgressionChord> chords) => string.Join(" ", chords.Select(static chord => $"{chord.Symbol}|{chord.Degree}"));

    /// <summary>Whether <paramref name="part"/> is heard inside <paramref name="whole"/>, in a row.</summary>
    private static bool Within(ProgressionChord[] part, ProgressionChord[] whole) =>
        Enumerable.Range(0, whole.Length - part.Length + 1).Any(start => whole.Skip(start).Take(part.Length).SequenceEqual(part));
}