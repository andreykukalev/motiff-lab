using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The hints of «Сам» that music-core words (v1.18 «Сначала сам», plan item 4; understand's "tryFirst"): where the melody
/// goes (<see cref="LineContour"/>), the first note of each hand, the key of the place and its tonic, and the chords as a
/// move. Each is a fact, offered only where music-core can say it: no line, no key it can stand by, no clear chord, no
/// hint, never a guess. The hints the app draws on the notes (the rhythm, a hand, the roll) and those other rules already
/// word («Из каких кусков», «Упростить») are not here. No hint names a place of the notes it hides: none rings them.
/// Pure: the same notes, keys and chords give the same hints.
/// </summary>
internal static class TryFirstHints
{
    /// <summary>The first notes' fact id: its places are the first note of each hand, which the iPad puts back on the closed notes.</summary>
    public const string FirstNotesId = "tryFirst.firstNotes";

    /// <summary>The key's fact id.</summary>
    public const string KeyId = "tryFirst.key";

    /// <summary>The chords' fact id.</summary>
    public const string ChordsId = "tryFirst.chords";

    /// <summary>The hints music-core words for the selection, in the order of the ladder (plan item 4), with the doubt of the notes they rest on as the screen writes it and in words (<see cref="NoteDoubt.OnScreen"/>).</summary>
    /// <param name="chosen">The selection's notes in the key shown, in time order (<see cref="MotifAnalyzer.Chosen"/>).</param>
    /// <param name="map">The piece's key and harmony lanes in the key shown (<see cref="PieceDna.HarmonyOf"/>), with their doubt.</param>
    /// <param name="doubt">The piece's recognised notes still to check.</param>
    /// <param name="naming">How notes are named: syllables or letters, as the roll names them.</param>
    public static IReadOnlyList<MotifFact> Of(IReadOnlyList<Note> chosen, MotifSelection selection, MeterMap meter, PieceDna map, NoteDoubt doubt, NoteNaming naming, Words w)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(selection);
        ArgumentNullException.ThrowIfNull(map);
        ArgumentNullException.ThrowIfNull(doubt);
        if (chosen.Count == 0)
        {
            return [];
        }

        DnaKey? place = KeyAt(map, selection.Span);
        int fifths = place?.Key.Fifths ?? 0;
        string Name(Note note) => NoteNames.Name(note.Pitch.MidiNumber, fifths, naming);
        MotifFact?[] hints =
        [
            LineContour.Fact(chosen, meter, Name, w),
            FirstNotes(chosen, Name, w),
            place is null ? null : Key(place, chosen, naming, w),
            Chords(map, chosen, selection, w),
        ];
        return [.. hints.OfType<MotifFact>().Select(hint => doubt.OnScreen(hint, Doubtful(hint), meter))];

        // The key is read from its whole stretch: with no doubtful note in the selection itself, the stretch's count.
        IReadOnlyList<int> Doubtful(MotifFact hint) => doubt.BarsUnder(hint, selection.NoteIds) switch
        {
            { Count: 0 } when hint.Id == KeyId && place is { Inferred: true } => doubt.BarsIn(place.Span),
            var bars => bars,
        };
    }

    /// <summary>The stretch of the key lane the selection starts in: the key of the place (the map's, never a second reading).</summary>
    private static DnaKey? KeyAt(PieceDna map, TickSpan span) =>
        map.Keys.LastOrDefault(key => key.Span.Onset <= span.Onset) ?? map.Keys.FirstOrDefault(key => key.Span.Onset < span.End);

    /// <summary>
    /// «Правая — с ми², левая — с ля.»: the first note of each hand as playback plays the hands (<see cref="SelectionFilter.ForHand"/>),
    /// the right's highest and the left's lowest where several start together; one first note where the notes carry no hand.
    /// Each a place, which the iPad puts back on the closed notes; inferred where a hand is the app's guess.
    /// </summary>
    internal static MotifFact FirstNotes(IReadOnlyList<Note> chosen, Func<Note, string> name, Words w)
    {
        List<(string Hand, Note Note)> firsts = [];
        foreach (Hand hand in new[] { Hand.Right, Hand.Left })
        {
            Note[] notes = [.. chosen.Where(SelectionFilter.ForHand(hand).Matches)];
            if (notes.Length > 0)
            {
                firsts.Add((hand == Hand.Right ? w.T("right hand", "правая") : w.T("left hand", "левая"), First(notes, hand)));
            }
        }

        if (firsts.Count == 0)
        {
            firsts.Add(("", First([.. chosen], Hand.Right)));
        }

        string text = firsts[0].Hand.Length == 0
            ? w.T($"It starts on {name(firsts[0].Note)}.", $"Первая нота — {name(firsts[0].Note)}.")
            : Words.Capitalize(string.Join(w.T("; ", ", "), firsts.Select(first => w.T($"{first.Hand}: {name(first.Note)}", $"{first.Hand} — с {name(first.Note)}")))) + ".";
        bool guessed = firsts.Any(static first => first.Note.Hand is { Attribution.Provenance: Provenance.Inferred or Provenance.Detected });
        string basis = w.T(
            "The first note each hand plays in the selection: the right hand's highest and the left hand's lowest where several start together.",
            "Первая нота каждой руки в выделенном: у правой верхняя, у левой нижняя, если вместе начинаются несколько.")
            + (guessed ? w.T(" The hands are the app's guess.", " Руки предположены приложением.") : "");
        return new MotifFact(FirstNotesId, FactLens.Melody, guessed ? FactCertainty.Inferred : FactCertainty.Detected, text, basis)
        {
            Places = [.. firsts.Select(first => FactPlace.Of(first.Hand.Length == 0 ? name(first.Note) : $"{first.Hand}: {name(first.Note)}", [first.Note]))],
        };
    }

    /// <summary>The first onset's note of a hand: the highest for the right, the lowest for the left.</summary>
    private static Note First(Note[] notes, Hand hand)
    {
        Tick onset = notes.Min(static note => note.Span.Onset);
        IEnumerable<Note> together = notes.Where(note => note.Span.Onset == onset);
        return hand == Hand.Right ? together.MaxBy(static note => note.Pitch.MidiNumber)! : together.MinBy(static note => note.Pitch.MidiNumber)!;
    }

    /// <summary>
    /// «Ля минор. Дом — ля; отрывок заканчивается дома.»: the key of the place as the map's key lane reads it, its tonic, and
    /// whether the selection's last bass note is the tonic. Inferred where the mode was chosen from the notes; uncertain,
    /// said «похоже», where the file gives no key at all.
    /// </summary>
    private static MotifFact Key(DnaKey place, IReadOnlyList<Note> chosen, NoteNaming naming, Words w)
    {
        MusicalKey key = place.Key;
        string tonic = NoteNames.Name(60 + key.TonicPitchClass, key.Fifths, naming, octave: false);
        Tick last = chosen.Max(static note => note.Span.Onset);
        bool home = chosen.Where(note => note.Span.Onset == last).MinBy(static note => note.Pitch.MidiNumber)!.Pitch.PitchClass == key.TonicPitchClass;
        string name = Words.Capitalize(key.NameIn(w));
        string said = place.KeyInferred ? w.T($"Probably {key.NameIn(w)}", $"Похоже, {key.NameIn(w)}") : name;
        string ends = home
            ? w.T($"the passage ends at home, on {tonic}", $"отрывок заканчивается дома, на {tonic}")
            : w.T($"the passage does not end on {tonic}", $"отрывок заканчивается не на {tonic}");
        string text = w.T($"{said}. Home is {tonic}; {ends}.", $"{said}. Дом — {tonic}; {ends}.");
        string basis = place switch
        {
            { Own: true } => w.T("You named the key here.", "Тональность здесь назвали вы."),
            { KeyInferred: true } => w.T("The file gives no key: it was chosen from the notes, so it may be another.", "Тональности в файле нет: она выбрана по нотам, поэтому может быть и другой."),
            { ModeInferred: true } => w.T("The key signature is the file's; major or minor was chosen from the notes of this stretch.", "Ключевые знаки — из файла; мажор или минор выбран по нотам этого места."),
            _ => w.T("The key the file states here.", "Тональность, которую файл указывает здесь."),
        };
        FactCertainty certainty = place.KeyInferred ? FactCertainty.Uncertain : place.ModeInferred ? FactCertainty.Inferred : FactCertainty.Detected;
        return new MotifFact(KeyId, FactLens.Key, certainty, text, basis) { Named = place.Own ? [.. chosen.Select(static note => note.Id)] : [] };
    }

    /// <summary>
    /// «Am → E → Am · T → D → T»: the selection's chords as a move, by the one chain rule the map's progressions are made of
    /// (<see cref="ChordProgressions.Chains"/>, the longest of its bars); «Один аккорд: Am · T» where one holds them; null
    /// where no bar holds a clear chord.
    /// </summary>
    private static MotifFact? Chords(PieceDna map, IReadOnlyList<Note> chosen, MotifSelection selection, Words w)
    {
        if (ChordProgressions.Chains(map, selection.FirstBar, selection.LastBar).MaxBy(static chain => chain.Count) is not { Count: > 0 } moves)
        {
            return null;
        }

        string said = HarmonyReturns.Said(moves, w);
        string text = moves.Count == 1 ? w.T($"One chord: {said}.", $"Один аккорд: {said}.") : $"{said}.";
        string basis = w.T(
            "The selection's chords bar by bar as the piece map reads them: in each bar the chord held longest, by its triad; an unclear chord is left out.",
            "Аккорды выделения по тактам, как их читает карта пьесы: в каждом такте аккорд, звучащий дольше всех, по трезвучию; неуверенный аккорд не назван.");
        (int, int)[] bars = [(moves[0].FirstBar, moves[^1].LastBar)];
        OwnChord[] own = [.. OwnInMove.Certain(map, bars)];
        var fact = new MotifFact(ChordsId, FactLens.Harmony, FactCertainty.Inferred, text, basis)
        {
            Named = [.. chosen.Where(note => own.Any(chord => chord.Span.Contains(note.Span.Onset))).Select(static note => note.Id)],
        };
        return OwnInMove.On(fact, map, bars);
    }
}