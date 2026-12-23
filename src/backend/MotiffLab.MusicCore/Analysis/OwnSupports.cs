using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// Names what each fact stands on of the musician's (decision record 0046, section 5): their chords where the fact is read
/// from chords, their key where it is read from the key, their tempo where it tells the tempo. Laid over the analysers'
/// facts, whose text and certainty stay as they are. Pure.
/// </summary>
internal sealed class OwnSupports(OwnReading own, int? tempo, MeterMap meter, Words words)
{
    /// <summary>The facts read from the chords; the bass line and the notes two chords share are the notes'.</summary>
    private static readonly HashSet<string> s_onChords = new(StringComparer.Ordinal) { "harmony.chords", "harmony.motion", "harmony.rhythm", HarmonyReturns.FactId, TryFirstHints.ChordsId };

    /// <summary>The facts that name the key or count steps from it.</summary>
    private static readonly HashSet<string> s_onKey = new(StringComparer.Ordinal) { "key", "melody.degrees", "harmony.motion", HarmonyReturns.FactId, TryFirstHints.KeyId, TryFirstHints.ChordsId };

    private readonly BarText _shown = BarText.OnScreen(words, meter);
    private readonly BarText _spoken = BarText.Spoken(words);

    /// <summary>The facts about <paramref name="place"/>, each with what it stands on.</summary>
    public IReadOnlyList<MotifFact> On(IReadOnlyList<MotifFact> facts, TickSpan place) =>
        own.IsEmpty && tempo is null ? facts : [.. facts.Select(fact => On(fact, place))];

    /// <summary>A fact about <paramref name="place"/> with what it stands on there and at the places it names.</summary>
    public MotifFact On(MotifFact fact, TickSpan place)
    {
        TickSpan[] places = [place, .. fact.Places.Select(static named => named.Span)];
        List<FactSupport> supports = [];
        if (s_onChords.Contains(fact.Id))
        {
            supports.AddRange(own.Chords.Where(chord => places.Any(chord.Span.Overlaps)).Select(chord => Of(chord.Span)));
        }

        if ((s_onKey.Contains(fact.Id) || fact.Id.StartsWith("phrase.close.", StringComparison.Ordinal)) && places.Any(each => own.KeyAt(each.Onset) is not null))
        {
            supports.Add(Key);
        }

        if (tempo is not null && fact.Id == "character.tempo")
        {
            supports.Add(Whole(SupportKind.Tempo, words.T("your tempo", "ваш темп")));
        }

        return supports.Count == 0 ? fact : fact with { Supports = supports };
    }

    /// <summary>What a stop at <paramref name="tick"/> stands on: the musician's chord under it and the one named in its bar (<paramref name="named"/>), then their key.</summary>
    public IReadOnlyList<FactSupport> At(Tick tick, OwnChord? named) =>
        [.. own.Chords.Where(chord => chord.Span.Contains(tick) || chord == named).Select(chord => Of(chord.Span)), .. own.KeyAt(tick) is null ? [] : new[] { Key }];

    private FactSupport Key => Whole(SupportKind.Key, words.T("your key", "ваша тональность"));

    /// <summary>«ваш аккорд, 13.»: a chord by its bars.</summary>
    private FactSupport Of(TickSpan chord)
    {
        int[] bars = OwnPlaces.Bars(meter, chord);
        string Said(BarText text) => $"{words.T("your chord", "ваш аккорд")}, {text.Bars(bars, 1)}";
        return new FactSupport(SupportKind.Chord, Said(_shown), Said(_spoken), chord);
    }

    /// <summary>«ваши разделы»: what is counted by the musician's sections.</summary>
    public static FactSupport Sections(Words words) => Whole(SupportKind.Sections, words.T("your sections", "ваши разделы"));

    private static FactSupport Whole(SupportKind kind, string text) => new(kind, text, text, null);
}