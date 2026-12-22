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
            ChordQuality.Major => w.T($"{root} major", $"{root} мажор"),
            ChordQuality.Minor => w.T($"{root} minor", $"{root} минор"),
            ChordQuality.Diminished => w.T($"{root} diminished", $"уменьшённое трезвучие от {root}"),
            ChordQuality.Augmented => w.T($"{root} augmented", $"увеличенное трезвучие от {root}"),
            ChordQuality.Suspended4 => w.T($"{root} with a fourth (sus4)", $"{root} с квартой (sus4)"),
            ChordQuality.Dominant7 => w.T($"{root} seven", $"септаккорд от {root}"),
            _ => w.T($"{root} diminished seventh", $"уменьшённый септаккорд от {root}"),
        };
    }

    /// <summary>The move's name in plain words (plan item 3); a path of no kind is named by its chords: «Am → C».</summary>
    private static string MoveName(MoveKind kind, Node[] chords, Words w) => kind switch
    {
        MoveKind.Slide => w.T("The chord slides one note at a time", "Аккорд сползает по одной ноте"),
        MoveKind.MajorAndBack => w.T("Through the major and back", "Через мажор и обратно"),
        MoveKind.CircleThrough => w.T($"A circle through {DominantRoot(chords, w)}", $"Круг через {DominantRoot(chords, w)}"),
        MoveKind.AwayAndBack => w.T("Away and back", "Уйти и вернуться"),
        MoveKind.Home => w.T("Home", "Домой"),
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
            sentences.Add(held.Length == 1 ? w.T($"{names} stays under the finger.", $"{names} остаётся под пальцем.") : w.T($"{names} stay under the fingers.", $"{names} остаются под пальцами."));
        }

        bool back = hand.Length == 3 && hand[0].Select(static tone => tone.Midi).SequenceEqual(hand[2].Select(static tone => tone.Midi));
        for (int i = 1; i <= (back ? 1 : Math.Min(hand.Length - 1, MostSaidSteps)); i++)
        {
            if (Moved(hand[i - 1], hand[i], w) is { } moved)
            {
                sentences.Add(Words.Capitalize(i == 1 ? moved : w.T($"then {moved}", $"потом {moved}")) + (back ? w.T(", and back again", " и обратно") : "") + ".");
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
            .. come.Length == 0 ? gone.Select(tone => w.T($"{tone.Name.Said(w)} is lifted", $"{tone.Name.Said(w)} снимается")) : [],
            .. led.Select(pair => pair.Partner.Midi > pair.Tone.Midi
                ? w.T($"{pair.Tone.Name.Said(w)} goes up to {pair.Partner.Name.Said(w)}", $"{pair.Tone.Name.Said(w)} поднимается на {pair.Partner.Name.Said(w)}")
                : w.T($"{pair.Tone.Name.Said(w)} goes down to {pair.Partner.Name.Said(w)}", $"{pair.Tone.Name.Said(w)} опускается на {pair.Partner.Name.Said(w)}")),
            .. come.Where(tone => !led.Any(pair => pair.Partner.Midi == tone.Midi)).Select(tone => w.T($"{tone.Name.Said(w)} is added", $"добавляется {tone.Name.Said(w)}")),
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
            return form ? w.T($"The chords of section {label} were found unsure.", $"Аккорды раздела {label} найдены неуверенно.")
                : w.T("The chords of the piece were found unsure.", "Аккорды пьесы найдены неуверенно.");
        }

        string subject = form ? w.T($"Section {label}", $"Раздел {label}") : w.T("The piece", "Пьеса");
        if (kind == StretchKind.Descent)
        {
            // A bass that keeps going down, or stays, from bead to bead (three steps in four or more): the chords slide down.
            int falling = Enumerable.Range(1, Math.Max(0, descent.Count - 1)).Count(i => descent[i].Low <= descent[i - 1].Low);
            return DescentShareOf * falling >= DescentShare * (descent.Count - 1)
                ? w.T($"{subject} slides down chord by chord and hardly comes back.", $"{subject} сползает вниз от аккорда к аккорду и почти не возвращается.")
                : w.T($"{subject} goes from chord to chord and hardly comes back.", $"{subject} идёт от аккорда к аккорду и почти не возвращается.");
        }

        if (moves.FirstOrDefault(static move => move.Kind == MoveKind.CircleThrough) is { } circle)
        {
            string root = DominantRoot([.. nodes.Where(node => circle.Chords.Contains(node.Chord.Id))], w);
            return w.T($"{subject} goes round a circle through {root} {w.Times(circle.Passages.Count)}.", $"{subject} {w.Times(circle.Passages.Count)} проходит круг через {root}.");
        }

        Node[] main = [.. nodes.OrderByDescending(static node => node.Chord.Bars).Take(2)];
        if (main.Length == 2 && TwoChordsShareOf * main.Sum(static node => node.Chord.Bars) >= TwoChordsShare * nodes.Sum(static node => node.Chord.Bars))
        {
            string between = w.T($"{subject} moves between two chords, {main[0].Chord.Symbol} and {main[1].Chord.Symbol}", $"{subject} ходит между двумя аккордами, {main[0].Chord.Symbol} и {main[1].Chord.Symbol}");
            // In a minor key, the visits to its relative major, named (Für Elise's B moves between F, itself major, and Am):
            // «и один раз заходит в до мажор»; none said when that chord is one of the two.
            ChordLabel relative = new((key.TonicPitchClass + 3) % 12, ChordQuality.Major);
            int major = key.Mode == KeyMode.Minor && !main.Any(node => node.Triad == relative)
                ? chains.SelectMany(static chain => chain).Count(link => ChordProgressions.Triad(link.Source.Chord) == relative)
                : 0;
            string name = Name(relative, key, w);
            return major == 0 ? $"{between}."
                : w.T($"{between}, and goes into {name} {w.Times(major)}.", $"{between}, и {(major == 1 ? "один раз" : w.Times(major))} заходит в {name}.");
        }

        string chords = w.Count(nodes.Count, "chord", "chords", "аккорд", "аккорда", "аккордов");
        // «Раздел A · 1: 9 аккордов», not «В разделе A · 1 9 аккордов»: a split's number never runs into the count.
        return form ? w.T($"Section {label} has {chords}; home is {key.NameIn(w)}.", $"Раздел {label}: {chords}, дом — {key.NameIn(w)}.")
            : w.T($"The piece has {chords}; home is {key.NameIn(w)}.", $"В пьесе {chords}, дом — {key.NameIn(w)}.");
    }
}