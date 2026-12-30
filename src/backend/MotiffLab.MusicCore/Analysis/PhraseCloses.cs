using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>One of the musician's phrases as the analyses read it: its number, its span and the bars it touches.</summary>
/// <param name="Number">1 for the first phrase of the piece, then in order.</param>
public sealed record PhraseSpan(int Number, TickSpan Span, int FirstBar, int LastBar)
{
    /// <summary>Bars the phrase touches, counting a bar it starts or ends inside.</summary>
    public int BarCount => LastBar - FirstBar + 1;

    /// <summary>
    /// The musician's phrases that end within a piece ending at <paramref name="end"/>, with their bars: the only phrases
    /// an analysis reads (rule 4 of the brief's 7.1). None while the musician has set none: nothing is found in their place.
    /// </summary>
    public static IReadOnlyList<PhraseSpan> Of(OwnPhrases phrases, MeterMap meter, Tick end)
    {
        ArgumentNullException.ThrowIfNull(phrases);
        ArgumentNullException.ThrowIfNull(meter);
        return [.. phrases.Within(end).Select(phrase =>
            new PhraseSpan(phrase.Number, phrase.Span, meter.BarAt(phrase.Span.Onset).Number, meter.BarAt(new Tick(phrase.Span.End.Value - 1)).Number))];
    }
}

/// <summary>How a phrase ends, read from the last notes to start in it (decision record 0013, #133).</summary>
public enum CloseKind
{
    /// <summary>The phrase ends on the tonic: a full close.</summary>
    Full,

    /// <summary>The phrase ends on the dominant, the second degree or the leading note: a half close, so it asks to go on.</summary>
    Half,

    /// <summary>The phrase ends on another note, or has no notes, so no close is read.</summary>
    None,
}

/// <summary>How a phrase ends: its last notes read as scale degrees of the key.</summary>
/// <param name="Phrase">The phrase.</param>
/// <param name="Kind">The close read from the degrees.</param>
/// <param name="TopName">The highest of the last notes, spelt in the key; null when the phrase has no notes.</param>
/// <param name="Degree">The scale degree of that note, 1 to 7; null when it is outside the scale or there is none.</param>
/// <param name="Attribution">Inferred, with <see cref="PhraseCloses.CloseConfidence"/>, or less when the key itself is uncertain.</param>
/// <param name="Place">The last notes to start in the phrase; null when it has none.</param>
public sealed record PhraseClose(PhraseSpan Phrase, CloseKind Kind, string? TopName, int? Degree, Attribution Attribution, FactPlace? Place)
{
    /// <summary>The key the musician named there, which the close is read in; null for the piece's as the app reads it (<see cref="PhraseCloses.Key"/>).</summary>
    internal MusicalKey? OwnKey { get; init; }
}

/// <summary>
/// How each of the musician's phrases ends (#133, decision record 0013): the last notes to start in a phrase, read as scale
/// degrees of the key the piece states or that its pitches fit best. The tonic is a full close; the dominant, the second
/// degree and the leading note a half close. The harmony is not analysed, so a close is inferred, and uncertain when the key is.
/// </summary>
/// <remarks>Pure: the same phrases, notes, key signature and language give the same closes.</remarks>
public sealed class PhraseCloses
{
    /// <summary>A phrase ending on the tonic often closes, but the harmony under it is not read, so a close is not certain.</summary>
    public const double CloseConfidence = 0.6;

    private readonly Words _words;

    private PhraseCloses(IReadOnlyList<PhraseClose> closes, KeyReading key, Words words)
    {
        Closes = closes;
        Key = key;
        _words = words;
    }

    /// <summary>How each phrase ends, in phrase order.</summary>
    public IReadOnlyList<PhraseClose> Closes { get; }

    /// <summary>The key the closes are read in where the musician named none, with how sure it is.</summary>
    public KeyReading Key { get; }

    /// <summary>The closes of <paramref name="phrases"/>, read from the piece's <paramref name="notes"/> and its key signature at the start, if any; in the key the musician named, where <paramref name="own"/> holds one.</summary>
    internal static PhraseCloses Read(IReadOnlyList<PhraseSpan> phrases, IEnumerable<Note> notes, KeySignature? signature, Words words = default, OwnReading? own = null)
    {
        ArgumentNullException.ThrowIfNull(phrases);
        ArgumentNullException.ThrowIfNull(notes);
        Note[] all = [.. notes];
        KeyReading key = MotifAnalyzer.ReadKey(all, signature);
        return new PhraseCloses([.. phrases.Select(phrase => own?.KeyAt(new Tick(phrase.Span.End.Value - 1)) is { } named
            ? ReadClose(phrase, all, new KeyReading(named.Key, FactCertainty.Detected, null) { Own = true }, words) with { OwnKey = named.Key }
            : ReadClose(phrase, all, key, words))], key, words);
    }

    /// <summary>How the phrase <paramref name="number"/> ends.</summary>
    public PhraseClose Of(int number) => Closes[number - 1];

    /// <summary>The fact about how a phrase ends for Understand (S1-A4), in the structure lens: inferred, with what it is read from; null where no close is read, for that says nothing.</summary>
    public MotifFact? Fact(PhraseSpan phrase)
    {
        ArgumentNullException.ThrowIfNull(phrase);
        PhraseClose close = Of(phrase.Number);
        string? text = close switch
        {
            { Kind: CloseKind.Full } => _words.T(
                $"Phrase {phrase.Number} ends on {close.TopName}, the tonic: a full close.",
                $"Фраза {phrase.Number} заканчивается на {close.TopName}, тонике: полная каденция."),
            { Kind: CloseKind.Half, Degree: { } half } => _words.T(
                $"Phrase {phrase.Number} ends on {close.TopName}, {DegreeName(half, _words)}: a half close.",
                $"Фраза {phrase.Number} заканчивается на {close.TopName}, {DegreeName(half, _words)}: половинная каденция."),
            // A note outside the scale over the dominant in the bass still reads as a half close.
            { Kind: CloseKind.Half } => _words.T(
                $"Phrase {phrase.Number} ends on {close.TopName}, outside the scale, over the dominant in the bass: a half close.",
                $"Фраза {phrase.Number} заканчивается на {close.TopName}, вне звукоряда, над доминантой в басу: половинная каденция."),
            _ => null,
        };
        if (text is null)
        {
            return null;
        }

        MusicalKey key = close.OwnKey ?? Key.Key;
        string named = close.OwnKey is null ? KeyBasis() : _words.T("you named it", "её назвали вы");
        string basis = _words.T(
            $"The last notes to start in the phrase, read as degrees of {key.Name} ({named}). The tonic reads as a full close; the dominant, the second degree and the leading note as a half close. The harmony under them is not analysed.",
            $"Последние ноты, начинающиеся во фразе, прочитаны как ступени тональности {key.NameIn(_words)} ({named}). Тоника читается как полная каденция; доминанта, вторая ступень и вводный тон — как половинная. Гармония под ними не анализируется.");
        return new MotifFact($"phrase.close.{phrase.Number}", FactLens.Structure, close.Attribution.Confidence < CloseConfidence ? FactCertainty.Uncertain : FactCertainty.Inferred, text, basis)
        {
            Places = close.Place is { } place ? [place] : [],
        };
    }

    private static PhraseClose ReadClose(PhraseSpan phrase, Note[] notes, KeyReading key, Words words)
    {
        double confidence = key.Certainty == FactCertainty.Uncertain ? CloseConfidence / 2 : CloseConfidence;
        var attribution = new Attribution(Provenance.Inferred, confidence);
        Note[] inside = [.. notes.Where(note => phrase.Span.Contains(note.Span.Onset))];
        if (inside.Length == 0)
        {
            return new PhraseClose(phrase, CloseKind.None, null, null, attribution, null);
        }

        Tick last = inside.Max(note => note.Span.Onset);
        Note[] lastNotes = [.. inside.Where(note => note.Span.Onset == last).OrderByDescending(note => note.Pitch.MidiNumber)];
        Note top = lastNotes[0];
        Note? bass = lastNotes.Length > 1 ? lastNotes[^1] : null;
        int? topDegree = Degree(key.Key, top.Pitch.MidiNumber);
        int? bassDegree = bass is null ? null : Degree(key.Key, bass.Pitch.MidiNumber);
        CloseKind kind = (topDegree, bassDegree) switch
        {
            (3 or 5, 1) => CloseKind.Full,
            (not (1 or 2 or 5 or 7), 5) => CloseKind.Half,
            _ => On(topDegree),
        };
        string name = key.Key.Spell(top.Pitch.MidiNumber, words);
        string place = words.T($"the last notes of phrase {phrase.Number}, {name}", $"последние ноты фразы {phrase.Number}, {name}");
        return new PhraseClose(phrase, kind, name, topDegree, attribution, FactPlace.Of(place, lastNotes));
    }

    /// <summary>The close a melody's last note makes alone: full on the tonic, half on the dominant, the second degree or the leading note.</summary>
    internal static CloseKind On(int? degree) => degree switch
    {
        1 => CloseKind.Full,
        2 or 5 or 7 => CloseKind.Half,
        _ => CloseKind.None,
    };

    /// <summary>The scale degree, 1 to 7, of a note in the key; null for a note outside the scale.</summary>
    internal static int? Degree(MusicalKey key, int midiNumber)
    {
        ScalePosition position = ScaleSteps.Locate(key, midiNumber);
        return position.Alteration == 0 ? (((position.Step % ScaleSteps.StepsPerOctave) + ScaleSteps.StepsPerOctave) % ScaleSteps.StepsPerOctave) + 1 : null;
    }

    private string KeyBasis() => Key.Certainty switch
    {
        FactCertainty.Detected => _words.T("stated by the file", "указана в файле"),
        FactCertainty.Uncertain => _words.T(
            $"a weak reading of the pitches; {Key.RunnerUp?.Name} fits almost as well",
            $"слабое чтение по высотам; {Key.RunnerUp?.NameIn(_words)} подходит почти так же"),
        _ => _words.T("read from the pitches", "прочитана по высотам"),
    };

    /// <summary>The degree of a half close as the sentence names it after "ends on E5, …": "the dominant"; "доминанте" (the dative, after "на").</summary>
    private static string DegreeName(int degree, Words words) => degree switch
    {
        2 => words.T("the second degree", "второй ступени"),
        3 => words.T("the third degree", "третьей ступени"),
        4 => words.T("the fourth degree", "четвёртой ступени"),
        5 => words.T("the dominant", "доминанте"),
        6 => words.T("the sixth degree", "шестой ступени"),
        _ => words.T("the leading note", "вводном тоне"),
    };
}