using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The recognised notes the player still has to check, and the doubt they carry into what is read from them (decision
/// record 0027, section 12; #352): a chord, a key or an Insights fact built on such notes is shown as uncertain and says
/// that it rests on recognised notes to check, and in which bars.
/// </summary>
/// <remarks>
/// <para>
/// A note is doubtful when it was recognised (<see cref="Provenance.Detected"/>: read from a scan or heard in a
/// recording) and starts in a bar with an open Check flag about the notes. A flag that only the hands were guessed is not
/// one: it doubts which hand plays a note, not its pitch, onset or length. The chords and keys never read the hands; the
/// texture fact and the musical ideas' melody line do, when the notes carry both hands, so a guessed hand can change
/// them; this doubt is about the notes, not the hands, and does not mark them for it. Fixing the note makes it user-edited, and "Looks right"
/// resolves the bar's flags (for a scan its notes become user-confirmed); either way it is no longer doubtful, so the
/// doubt goes from everything that rested on it. Imported notes are never doubtful: a piece without recognised notes
/// reads exactly as before.
/// </para>
/// <para>
/// The doubt is laid over the analysers' results, which stay as they are: the chord finder, the key reading and the
/// facts read the same notes the same way. Pure and deterministic: the same notes, meter and open bars give the same
/// doubt.
/// </para>
/// </remarks>
public sealed class NoteDoubt
{
    private readonly Dictionary<string, (int Bar, Tick Onset)> _notes;
    private readonly Words _words;

    private NoteDoubt(Dictionary<string, (int Bar, Tick Onset)> notes, Words words)
    {
        _notes = notes;
        _words = words;
    }

    /// <summary>No doubtful notes: every result reads as the analysers give it.</summary>
    public static NoteDoubt None { get; } = new(new Dictionary<string, (int, Tick)>(StringComparer.Ordinal), Words.English);

    /// <summary>Whether no note is doubtful.</summary>
    public bool IsEmpty => _notes.Count == 0;

    /// <summary>The doubtful notes' ids, in ordinal order.</summary>
    public IReadOnlyList<string> NoteIds => [.. _notes.Keys.Order(StringComparer.Ordinal)];

    /// <summary>The bars that hold doubtful notes, in order.</summary>
    public IReadOnlyList<int> Bars => [.. _notes.Values.Select(static note => note.Bar).Distinct().Order()];

    /// <summary>
    /// The doubtful notes of a piece: the recognised ones that start in a bar with an open Check flag.
    /// </summary>
    /// <param name="notes">The piece's notes as the player has them now, corrections applied.</param>
    /// <param name="openBars">The bars with an open Check flag about the notes (<c>CheckFlag.DoubtfulBars</c>).</param>
    public static NoteDoubt Of(IReadOnlyList<Note> notes, MeterMap meter, IEnumerable<int> openBars, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(openBars);
        var bars = openBars.ToHashSet();
        var doubtful = new Dictionary<string, (int Bar, Tick Onset)>(StringComparer.Ordinal);
        if (bars.Count == 0)
        {
            return new NoteDoubt(doubtful, words);
        }

        foreach (Note note in notes)
        {
            if (note.Attribution.Provenance != Provenance.Detected)
            {
                continue;
            }

            int bar = meter.BarAt(note.Span.Onset).Number;
            if (bars.Contains(bar))
            {
                doubtful[note.Id] = (bar, note.Span.Onset);
            }
        }

        return new NoteDoubt(doubtful, words);
    }

    /// <summary>The bars of the doubtful notes among <paramref name="noteIds"/>, in order; empty when none is doubtful.</summary>
    public IReadOnlyList<int> BarsOf(IEnumerable<string> noteIds)
    {
        ArgumentNullException.ThrowIfNull(noteIds);
        return [.. noteIds.Where(_notes.ContainsKey).Select(id => _notes[id].Bar).Distinct().Order()];
    }

    /// <summary>The bars of the doubtful notes that start in a span, in order.</summary>
    public IReadOnlyList<int> BarsIn(TickSpan span) =>
        [.. _notes.Values.Where(note => note.Onset >= span.Onset && note.Onset < span.End).Select(static note => note.Bar).Distinct().Order()];

    /// <summary>
    /// "Rests on recognised notes still to check in bar 5." for the bars given; null for none.
    /// </summary>
    public string? Sentence(IReadOnlyList<int> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        if (bars.Count == 0)
        {
            return null;
        }

        string numbers = _words.Joined([.. bars.Select(static bar => bar.ToString(System.Globalization.CultureInfo.InvariantCulture))]);
        return Said(_words.InBars(numbers, bars.Count == 1), _words.Bars(numbers, bars.Count == 1));
    }

    /// <summary>The doubt's sentence: the bars after «in» in English, listed after the colon in Russian.</summary>
    private string Said(string inBars, string bars) => BarText.Ended(_words.T(
        $"Rests on recognised notes still to check {inBars}",
        $"Опирается на распознанные ноты, которые ещё нужно проверить: {bars}"));

    /// <summary>"The notes in bar 5 are still to check."; «Ноты в такте 5 ещё не проверены.» for the bars given; null for none.</summary>
    public string? Unchecked(IReadOnlyList<int> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        if (bars.Count == 0)
        {
            return null;
        }

        string where = _words.InBars(_words.Joined([.. bars.Select(static bar => bar.ToString(System.Globalization.CultureInfo.InvariantCulture))]), bars.Count == 1);
        return _words.T($"The notes {where} are still to check.", $"Ноты {where} ещё не проверены.");
    }

    /// <summary>
    /// The fact with the doubt of the notes it rests on: the notes of its places, or the whole selection when it names
    /// none. A detected or inferred fact becomes uncertain; an interpretation stays a reading. Either way it says
    /// where the notes to check are. A fact on no doubtful note is returned as it is.
    /// </summary>
    public MotifFact On(MotifFact fact, IEnumerable<string> selection)
    {
        ArgumentNullException.ThrowIfNull(fact);
        ArgumentNullException.ThrowIfNull(selection);
        if (IsEmpty)
        {
            return fact;
        }

        return Sentence(BarsUnder(fact, selection)) is { } doubt ? Doubted(fact, doubt) : fact;
    }

    /// <summary>The bars of the doubtful notes a fact rests on: the notes of its places, or the whole selection when it names none, but for those under what the musician named (<see cref="MotifFact.Named"/>).</summary>
    internal IReadOnlyList<int> BarsUnder(MotifFact fact, IEnumerable<string> selection)
    {
        string[] placed = [.. fact.Places.SelectMany(static place => place.NoteIds)];
        return BarsOf((placed.Length > 0 ? placed : selection).Except(fact.Named, StringComparer.Ordinal));
    }

    /// <summary>
    /// The fact with the doubt of the notes in <paramref name="bars"/> as a screen of version 2.0 writes it («…ещё нужно
    /// проверить: 24., 35–36.») and the same in words for a screen reader, both by <see cref="BarText"/>; the fact as it
    /// is for no bars. The facts the assistant is given keep the sentence of <see cref="On(MotifFact, IEnumerable{string})"/>.
    /// </summary>
    internal MotifFact OnScreen(MotifFact fact, IReadOnlyList<int> bars, MeterMap meter)
    {
        string Sentence(BarText text) => Said(text.In(bars, int.MaxValue), text.Bars(bars, int.MaxValue));
        return bars.Count == 0
            ? fact
            : Doubted(fact, Sentence(BarText.OnScreen(_words, meter))) with { DoubtSpoken = Sentence(BarText.Spoken(_words)) };
    }

    private static MotifFact Doubted(MotifFact fact, string doubt) => fact with
    {
        Certainty = fact.Certainty == FactCertainty.Interpretation ? FactCertainty.Interpretation : FactCertainty.Uncertain,
        Doubt = doubt,
    };

    /// <summary>The facts with the doubt of the notes each rests on (<see cref="On(MotifFact, IEnumerable{string})"/>).</summary>
    public IReadOnlyList<MotifFact> On(IReadOnlyList<MotifFact> facts, MotifSelection selection)
    {
        ArgumentNullException.ThrowIfNull(facts);
        ArgumentNullException.ThrowIfNull(selection);
        return IsEmpty ? facts : [.. facts.Select(fact => On(fact, selection.NoteIds))];
    }

    /// <summary>
    /// The key reading with the doubt of the selection's notes: a key read from notes that include doubtful ones is
    /// uncertain. A key the file states does not rest on the notes and stays as it is.
    /// </summary>
    public KeyReading? On(KeyReading? key, MotifSelection selection)
    {
        ArgumentNullException.ThrowIfNull(selection);
        return key is { Certainty: FactCertainty.Inferred } inferred && BarsOf(selection.NoteIds).Count > 0
            ? inferred with { Certainty = FactCertainty.Uncertain }
            : key;
    }

    /// <summary>A motif's analysis with the doubt in its key and facts.</summary>
    public MotifAnalysis On(MotifAnalysis analysis, MotifSelection selection)
    {
        ArgumentNullException.ThrowIfNull(analysis);
        return IsEmpty ? analysis : analysis with { Key = On(analysis.Key, selection), Facts = On(analysis.Facts, selection) };
    }

    /// <summary>The structure around a motif with the doubt in its facts; one of the whole piece rests on every note still to check in it.</summary>
    public StructureAnalysis On(StructureAnalysis structure, MotifSelection selection)
    {
        ArgumentNullException.ThrowIfNull(structure);
        return IsEmpty ? structure : structure with { Facts = [.. structure.Facts.Select(fact => On(fact, fact.OfWholePiece ? _notes.Keys : selection.NoteIds))] };
    }

    /// <summary>The harmony of a selection with the doubt in every chord built on doubtful notes and in its facts.</summary>
    public HarmonyAnalysis On(HarmonyAnalysis harmony, MotifSelection selection)
    {
        ArgumentNullException.ThrowIfNull(harmony);
        if (IsEmpty)
        {
            return harmony;
        }

        return harmony with
        {
            Chords = [.. harmony.Chords.Select(chord => chord.Own is null ? chord with { Doubt = Sentence(BarsOf(chord.NoteIds)) } : chord)],
            Facts = On(harmony.Facts, selection),
        };
    }

    /// <summary>
    /// Piece DNA with the doubt in its harmony lane, its keys and its circles: a bar's chord over doubtful notes is drawn
    /// as uncertain and says so; a key read from the notes of a stretch with doubtful notes says so too, and so does the
    /// circle of fifths of such a stretch, drawn as uncertain; a place of work on such notes says in which bars (v1.15). A stop
    /// read from such notes is left out: a wrong note there makes a stop where there is none. An idea heard nowhere else says
    /// which bars are still to check.
    /// </summary>
    public PieceDna On(PieceDna dna)
    {
        ArgumentNullException.ThrowIfNull(dna);
        if (IsEmpty)
        {
            return dna;
        }

        DnaChord[] harmony = [.. dna.Harmony.Select(chord => chord.Own is null && Sentence(BarsIn(chord.Span)) is { } doubt
            ? chord with { Clear = false, Doubt = doubt }
            : chord)];
        DnaKey[] keys = [.. dna.Keys.Select(key => key.Inferred && Sentence(BarsIn(key.Span)) is { } doubt ? key with { Doubt = doubt } : key)];
        DnaCircle[] circles = [.. dna.Circles.Select(circle => circle.Circle.Certainty == FactCertainty.Inferred && Sentence(BarsIn(circle.Span)) is { } doubt
            ? circle with { Circle = circle.Circle with { Certainty = FactCertainty.Uncertain }, Doubt = doubt }
            : circle)];
        PieceWork? work = dna.Work is { } measured
            ? measured with { Places = [.. measured.Places.Select(place => place with { Doubt = Unchecked(BarsOf(place.NoteIds)) })] }
            : null;
        DnaCadence[] cadences = [.. dna.Cadences.Where(stop => BarsOf(stop.NoteIds).Count == 0)];
        DnaIdea[] ideas = [.. dna.Ideas.Select(idea => idea.Occurrences.Count > 1 ? idea : idea with { Summary = $"{idea.Summary} {Sentence(Bars)}" })];
        return dna with { Harmony = harmony, Ideas = ideas, Summary = PieceDna.SummaryOf(dna.Form, dna.Keys, cadences, dna.Density, _words), Cadences = cadences, Keys = keys, Circles = circles, Work = work };
    }
}