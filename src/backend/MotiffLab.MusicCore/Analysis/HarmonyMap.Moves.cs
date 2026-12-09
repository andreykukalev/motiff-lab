using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The scheme's moves: the paths heard again, what each is, the hand that plays it and where (<see cref="HarmonyMap"/>).</summary>
internal sealed partial record HarmonyMap
{
    /// <summary>The first chord of a move's hand is stacked from middle C up (plan default 3).</summary>
    private const int FirstLowest = 60;

    /// <summary>The chords after it from the G below, so the hand can stay where it is.</summary>
    private const int NextLowest = 55;

    /// <summary>The fewest notes the left hand strikes at once for its chord to be taken as written.</summary>
    private const int BlockNotes = 3;

    /// <summary>The tempo the move's notes are written at; the card plays the place as written, not these.</summary>
    private const int MicrosecondsPerQuarter = 500_000;

    /// <summary>
    /// The successions the stretch holds again and again (<see cref="ChordProgressions.Recurring"/>), most heard first, each
    /// a move when none of its steps belongs to a move before it (a step is one move's, all of a move's steps its own): the
    /// steps returned say which move each belongs to.
    /// </summary>
    private static (List<MapMove> Moves, List<MapStep> Steps) Moves(PieceDna dna, Part part, List<Node> nodes, List<MapStep> steps, Note[] left, MusicalKey key, Names names, Words w)
    {
        var moves = new List<MapMove>();
        List<MapStep> claimed = [.. steps];
        foreach ((IReadOnlyList<ChordProgressions.Link> links, IReadOnlyList<ProgressionPassage> passages) in ChordProgressions.Recurring(dna, part.FirstBar, part.LastBar, names.Named))
        {
            Node[] chords = [.. links.Select(link => nodes.First(node => node.Named == link.Chord))];
            int[] at = [.. Enumerable.Range(1, chords.Length - 1)
                .Select(i => claimed.FindIndex(step => step.From == chords[i - 1].Chord.Id && step.To == chords[i].Chord.Id))];
            if (at.Any(index => claimed[index].Move is not null))
            {
                continue;
            }

            string id = $"m{moves.Count + 1}";
            foreach (int index in at)
            {
                claimed[index] = claimed[index] with { Move = id };
            }

            moves.Add(Move(dna, part, id, chords, links, passages, left, key, names, w));
        }

        return (moves, claimed);
    }

    private static MapMove Move(PieceDna dna, Part part, string id, Node[] chords, IReadOnlyList<ChordProgressions.Link> links, IReadOnlyList<ProgressionPassage> passages, Note[] left, MusicalKey key, Names names, Words w)
    {
        MoveKind kind = KindOf(chords);
        WrittenTone[][]? written = Written(dna, links, left);
        WrittenTone[][] hand = written ?? Composed(links);
        var score = new ReferenceScore(grandStaff: written is not null, fifths: key.Fifths);
        for (int bar = 0; bar < hand.Length; bar++)
        {
            score.Chord(bar, hand[bar]);
        }

        // The functions in words where every chord has one, else the steps as the map's progressions say them («D к iv»).
        string functions = chords.All(static chord => chord.Named.Function != HarmonicFunction.None)
            ? string.Join(" → ", chords.Select(chord => HarmonyAnalyzer.FunctionName(chord.Named.Function, w)))
            : ChordProgressions.StepsOf(links, w);
        return new MapMove(
            id,
            MoveName(kind, chords, w),
            kind,
            [.. chords.Select(static chord => chord.Chord.Id)],
            $"{ChordProgressions.SymbolsOf(chords.Select(static chord => chord.Named))} · {functions}",
            [.. hand.Select(static voicing => (IReadOnlyList<int>)[.. voicing.Select(static tone => tone.Midi)])],
            written is not null,
            HandWords(hand, w),
            Where(dna, part, [.. chords.Select(static chord => chord.Named)], passages.Count, names, w),
            passages,
            score.Build(MicrosecondsPerQuarter, []).Mei);
    }

    /// <summary>What a move does, checked in the order of <see cref="MoveKind"/>: the paths that come back first, a slide only on one that does not.</summary>
    private static MoveKind KindOf(Node[] chords)
    {
        if (Returning(chords) is { } kind)
        {
            return kind;
        }

        ChordLabel[] triads = [.. chords.Select(static chord => chord.Triad)];
        if (chords.DistinctBy(static chord => chord.Chord.Id).Count() == chords.Length && Enumerable.Range(1, triads.Length - 1).All(i => Slides(triads[i - 1], triads[i])))
        {
            return MoveKind.Slide;
        }

        return chords[^1].Named.Function == HarmonicFunction.Tonic && chords[0].Named.Function != HarmonicFunction.Tonic ? MoveKind.Home : MoveKind.Plain;
    }

    /// <summary>
    /// What a move that comes back to its first chord does: through the minor's relative major, round a circle through the
    /// dominant, or away to one chord and back; null for a path that does not come back, or comes back otherwise.
    /// </summary>
    private static MoveKind? Returning(Node[] chords)
    {
        if (chords.Length <= 2 || chords[0].Chord.Id != chords[^1].Chord.Id)
        {
            return null;
        }

        ChordLabel first = chords[0].Triad;
        Node[] between = chords[1..^1];
        if (first.Quality == ChordQuality.Minor && between.Any(chord => chord.Triad.Quality == ChordQuality.Major && Mod12(chord.Triad.Root - first.Root) == 3))
        {
            return MoveKind.MajorAndBack;
        }

        if (between.DistinctBy(static chord => chord.Chord.Id).Count() >= 2 && between.Any(static chord => chord.Named.Function == HarmonicFunction.Dominant))
        {
            return MoveKind.CircleThrough;
        }

        return between.Length == 1 ? MoveKind.AwayAndBack : null;
    }

    /// <summary>Whether one chord goes to the next by a single tone moving a semitone, the others held.</summary>
    private static bool Slides(ChordLabel from, ChordLabel to)
    {
        int[] gone = [.. from.PitchClasses.Except(to.PitchClasses)];
        int[] come = [.. to.PitchClasses.Except(from.PitchClasses)];
        return from.PitchClasses.Count == to.PitchClasses.Count && gone.Length == 1 && come.Length == 1 && Math.Min(Mod12(gone[0] - come[0]), Mod12(come[0] - gone[0])) == 1;
    }

    /// <summary>
    /// The left hand's chords as written at the move's first place: for each chord, the first <see cref="BlockNotes"/> notes
    /// or more the left hand strikes at once in that chord's bars, every one of them a tone of the chord (not every tone need
    /// sound); null where one chord has none, and the app composes the hand (E-hmap-11).
    /// </summary>
    private static WrittenTone[][]? Written(PieceDna dna, IReadOnlyList<ChordProgressions.Link> links, Note[] left)
    {
        var hand = new List<WrittenTone[]>();
        foreach (ChordProgressions.Link link in links)
        {
            TickSpan span = ChordProgressions.Span(dna, link.FirstBar, link.LastBar);
            IReadOnlyList<SpelledName> names = link.Source.Chord.SpelledIn(link.Source.Key);
            Note[]? block = left.Where(note => span.Contains(note.Span.Onset)).GroupBy(static note => note.Span.Onset)
                .Select(static group => group.OrderBy(static note => note.Pitch.MidiNumber).ToArray())
                .FirstOrDefault(group => group.Length >= BlockNotes && group.All(note => link.Source.Chord.Contains(note.Pitch.PitchClass)));
            if (block is null)
            {
                return null;
            }

            hand.Add([.. block.Select(note => new WrittenTone(note.Pitch.MidiNumber, names[link.Source.Chord.Position(note.Pitch.PitchClass)]))]);
        }

        return [.. hand];
    }

    /// <summary>The voicings the app composes (plan default 3): the first chord close from middle C, each next the nearest to it.</summary>
    private static WrittenTone[][] Composed(IReadOnlyList<ChordProgressions.Link> links)
    {
        var hand = new List<WrittenTone[]>();
        foreach (ChordProgressions.Link link in links)
        {
            ChordLabel triad = ChordProgressions.Triad(link.Source.Chord);
            WrittenTone[] tones = [.. triad.SpelledIn(link.Source.Key).Select(static name => new WrittenTone(60 + name.PitchClass, name))];
            hand.Add(ChordReference.Nearest(tones, hand.Count == 0 ? null : hand[^1], hand.Count == 0 ? FirstLowest : NextLowest));
        }

        return [.. hand];
    }

    /// <summary>«Так 6 раз в разделе A и ещё в C.»: the places in the sections with the stretch's letter, and the other letters it is heard in.</summary>
    private static string Where(PieceDna dna, Part part, ProgressionChord[] chords, int heard, Names names, Words w)
    {
        if (part.Section is not { } section)
        {
            return w.T($"Like this {w.Times(heard)} in the piece.", $"Так {w.Times(heard)} в пьесе.");
        }

        int here = dna.Form.Where(other => other.Label == section.Label).Sum(other => ChordProgressions.PlacesOf(dna, chords, other.FirstBar, other.LastBar, names.Named).Count);
        string[] also = [.. dna.Form.Where(other => other.Label != section.Label && ChordProgressions.PlacesOf(dna, chords, other.FirstBar, other.LastBar, names.Named).Count > 0)
            .Select(static other => other.Label).Distinct(StringComparer.Ordinal)];
        return also.Length == 0
            ? w.T($"Like this {w.Times(here)} in section {section.Label}.", $"Так {w.Times(here)} в разделе {section.Label}.")
            : w.T($"Like this {w.Times(here)} in section {section.Label}, and also in {w.Joined(also)}.", $"Так {w.Times(here)} в разделе {section.Label} и ещё в {w.Joined(also)}.");
    }

    private static int Mod12(int value) => ((value % 12) + 12) % 12;
}