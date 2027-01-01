using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The scheme's words (plan item 3): a chord's name, a move's name, the hand's words and the stretch's sentence.</summary>
internal sealed partial record HarmonyMap
{
    /// <summary>Two chords holding two thirds of the stretch's clear bars or more (this many in <see cref="TwoChordsShareOf"/>): the stretch moves between them.</summary>
    private const int TwoChordsShare = 2;

    /// <summary>The parts <see cref="TwoChordsShare"/> counts in.</summary>
    private const int TwoChordsShareOf = 3;

    /// <summary>The share of a descent's steps whose bass goes down or stays for it to slide down: this many in <see cref="DescentShareOf"/>.</summary>
    private const int DescentShare = 3;

    /// <summary>The parts <see cref="DescentShare"/> counts in.</summary>
    private const int DescentShareOf = 4;

    /// <summary>The most steps of a move the hand's words follow.</summary>
    private const int MostSaidSteps = 3;

    /// <summary>
    /// A chord in words, by its root in the key: «ля минор», «септаккорд от ми», «уменьшённое трезвучие от си»; "A minor",
    /// "E seven", "B diminished".
    /// </summary>
    internal static string Name(ChordLabel triad, MusicalKey key, Words w)
    {
        string root = triad.SpelledIn(key)[0].Said(w);
        return triad.Quality switch
        {
            ChordQuality.Major => w.Say("analysis.harmonyMapWords.major", ("root", root)),
            ChordQuality.Minor => w.Say("analysis.harmonyMapWords.minor", ("root", root)),
            ChordQuality.Diminished => w.Say("analysis.harmonyMapWords.diminished", ("root", root)),
            ChordQuality.Augmented => w.Say("analysis.harmonyMapWords.augmented", ("root", root)),
            ChordQuality.Suspended4 => w.Say("analysis.harmonyMapWords.withAFourthSus4", ("root", root)),
            ChordQuality.Dominant7 => w.Say("analysis.harmonyMapWords.seven", ("root", root)),
            _ => w.Say("analysis.harmonyMapWords.diminishedSeventh", ("root", root)),
        };
    }

    /// <summary>The move's name in plain words (plan item 3); a path of no kind is named by its chords: «Am → C».</summary>
    private static string MoveName(MoveKind kind, Node[] chords, Words w) => kind switch
    {
        MoveKind.Slide => w.Say("analysis.harmonyMapWords.theChordSlidesOneNote"),
        MoveKind.MajorAndBack => w.Say("analysis.harmonyMapWords.throughTheMajorAndBack"),
        MoveKind.CircleThrough => w.Say("analysis.harmonyMapWords.aCircleThrough", ("dominantRoot", DominantRoot(chords, w))),
        MoveKind.AwayAndBack => w.Say("analysis.harmonyMapWords.awayAndBack"),
        MoveKind.Home => w.Say("analysis.harmonyMapWords.home"),
        _ => ChordProgressions.SymbolsOf(chords.Select(static chord => chord.Named)),
    };

    /// <summary>The root of the move's dominant, said: «соль», "G".</summary>
    private static string DominantRoot(Node[] chords, Words w)
    {
        Node dominant = chords.First(static chord => chord.Named.Function == HarmonicFunction.Dominant);
        return dominant.Triad.SpelledIn(dominant.First.Key)[0].Said(w);
    }

    /// <summary>
    /// What the hand does, by note names: the notes held through the move, then each step's notes that go up or down and to
    /// what, at most <see cref="MostSaidSteps"/> steps; a move that goes away and back says its one step and «и обратно».
    /// </summary>
    private static string HandWords(WrittenTone[][] hand, Words w)
    {
        var sentences = new List<string>();
        WrittenTone[] held = [.. hand[0].Where(tone => hand.All(voicing => voicing.Any(other => other.Midi == tone.Midi)))];
        if (held.Length > 0)
        {
            string names = Words.Capitalize(w.Joined([.. held.Select(tone => tone.Name.Said(w))]));
            sentences.Add(held.Length == 1 ? w.Say("analysis.harmonyMapWords.staysUnderTheFinger", ("names", names)) : w.Say("analysis.harmonyMapWords.stayUnderTheFingers", ("names", names)));
        }

        bool back = hand.Length == 3 && hand[0].Select(static tone => tone.Midi).SequenceEqual(hand[2].Select(static tone => tone.Midi));
        for (int i = 1; i <= (back ? 1 : Math.Min(hand.Length - 1, MostSaidSteps)); i++)
        {
            if (Moved(hand[i - 1], hand[i], w) is { } moved)
            {
                sentences.Add(w.Say("analysis.harmonyMapWords.andBackAgain", ("moved", Words.Capitalize(i == 1 ? moved : w.Say("analysis.harmonyMapWords.then", ("moved", moved)))), ("back", back)));
            }
        }

        return string.Join(" ", sentences);
    }

    /// <summary>
    /// The notes that leave one voicing for the next, lowest first, each to the arriving note its voice goes to
    /// (<see cref="ChordReference.Partners"/>), then the notes added: «ре поднимается на ми, фа опускается на ми, си
    /// поднимается на до»; with nothing arriving, the notes lifted.
    /// </summary>
    private static string? Moved(WrittenTone[] from, WrittenTone[] to, Words w)
    {
        WrittenTone[] gone = [.. from.Where(tone => !to.Any(other => other.Midi == tone.Midi)).OrderBy(static tone => tone.Midi)];
        WrittenTone[] come = [.. to.Where(tone => !from.Any(other => other.Midi == tone.Midi)).OrderBy(static tone => tone.Midi)];
        (WrittenTone Tone, WrittenTone Partner)[] led = come.Length == 0 ? [] : ChordReference.Partners(come, gone);
        string[] said =
        [
            .. come.Length == 0 ? gone.Select(tone => w.Say("analysis.harmonyMapWords.isLifted", ("said", tone.Name.Said(w)))) : [],
            .. led.Select(pair => pair.Partner.Midi > pair.Tone.Midi
                ? w.Say("analysis.harmonyMapWords.goesUpTo", ("said", pair.Tone.Name.Said(w)), ("said2", pair.Partner.Name.Said(w)))
                : w.Say("analysis.harmonyMapWords.goesDownTo", ("said", pair.Tone.Name.Said(w)), ("said2", pair.Partner.Name.Said(w)))),
            .. come.Where(tone => !led.Any(pair => pair.Partner.Midi == tone.Midi)).Select(tone => w.Say("analysis.harmonyMapWords.isAdded", ("said", tone.Name.Said(w)))),
        ];
        return said.Length == 0 ? null : string.Join(", ", said);
    }

    /// <summary>
    /// The stretch's sentence, the first template that fits: unsure; a descent; a circle through the dominant; two chords
    /// holding most of it, with the visits to the relative major; else how many chords and where home is.
    /// </summary>
    private static string Lead(Part part, StretchKind kind, List<Node> nodes, List<List<ChordProgressions.Link>> chains, List<MapMove> moves, List<MapBead> descent, MusicalKey key, Words w)
    {
        string label = part.Label;
        bool form = label.Length > 0;
        if (kind == StretchKind.Unclear)
        {
            return form ? w.Say("analysis.harmonyMapWords.theChordsOfSectionWere", ("label", label))
                : w.Say("analysis.harmonyMapWords.theChordsOfThePiece");
        }

        string subject = form ? w.Say("analysis.harmonyMapWords.section", ("label", label)) : w.Say("analysis.harmonyMapWords.thePiece");
        if (kind == StretchKind.Descent)
        {
            // A bass that keeps going down, or stays, from bead to bead (three steps in four or more): the chords slide down.
            int falling = Enumerable.Range(1, Math.Max(0, descent.Count - 1)).Count(i => descent[i].Low <= descent[i - 1].Low);
            return DescentShareOf * falling >= DescentShare * (descent.Count - 1)
                ? w.Say("analysis.harmonyMapWords.slidesDownChordByChord", ("subject", subject))
                : w.Say("analysis.harmonyMapWords.goesFromChordToChord", ("subject", subject));
        }

        if (moves.FirstOrDefault(static move => move.Kind == MoveKind.CircleThrough) is { } circle)
        {
            string root = DominantRoot([.. nodes.Where(node => circle.Chords.Contains(node.Chord.Id))], w);
            return w.Say("analysis.harmonyMapWords.goesRoundACircleThrough", ("subject", subject), ("root", root), ("passagesCount", circle.Passages.Count));
        }

        Node[] main = [.. nodes.OrderByDescending(static node => node.Chord.Bars).Take(2)];
        if (main.Length == 2 && TwoChordsShareOf * main.Sum(static node => node.Chord.Bars) >= TwoChordsShare * nodes.Sum(static node => node.Chord.Bars))
        {
            string between = w.Say("analysis.harmonyMapWords.movesBetweenTwoChordsAnd", ("subject", subject), ("symbol", main[0].Chord.Symbol), ("symbol2", main[1].Chord.Symbol));
            // In a minor key, the visits to its relative major, named (Für Elise's B moves between F, itself major, and Am):
            // «и один раз заходит в до мажор»; none said when that chord is one of the two.
            ChordLabel relative = new((key.TonicPitchClass + 3) % 12, ChordQuality.Major);
            int major = key.Mode == KeyMode.Minor && !main.Any(node => node.Triad == relative)
                ? chains.SelectMany(static chain => chain).Count(link => ChordProgressions.Triad(link.Source.Chord) == relative)
                : 0;
            string name = Name(relative, key, w);
            return major == 0 ? $"{between}."
                : w.Say("analysis.harmonyMapWords.andGoesIntoTimes", ("between", between), ("name", name), ("major", major));
        }

        string chords = w.Say("analysis.harmonyMapWords.chords", ("nodesCount", nodes.Count));
        // «Раздел A · 1: 9 аккордов», not «В разделе A · 1 9 аккордов»: a split's number never runs into the count.
        return form ? w.Say("analysis.harmonyMapWords.sectionHasHomeIs", ("label", label), ("chords", chords), ("key", key.NameIn(w)))
            : w.Say("analysis.harmonyMapWords.thePieceHasHomeIs", ("chords", chords), ("key", key.NameIn(w)));
    }
}