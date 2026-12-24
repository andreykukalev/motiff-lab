using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>
/// The facts digest (the AI companion study, section 4.4; CLAUDE.md: AI output cites fact IDs from the digest): a short,
/// deterministic listing of what music-core found in a range or in the whole piece, each item with an id, how sure it is
/// and where it is (as note addresses, never internal ids). A model's answer links facts only by the ids it
/// writes (<see cref="Answers.AnswerCheck"/>); everything else it says is
/// interpretation. The digest repeats what the analysers found and adds nothing: no notes, no timing beyond bars and
/// places, no analysis of its own.
/// </summary>
public sealed partial class FactsDigest
{
    /// <summary>The most facts a range's digest lists, the strongest first (<see cref="FactRanking"/>).</summary>
    internal const int MaxFacts = 10;

    /// <summary>The most note addresses a place lists; it says how many more it has.</summary>
    internal const int MaxPlaceNotes = 8;

    private FactsDigest(string scope, int firstBar, int lastBar, Hand? hand, IReadOnlyList<DigestItem> items, IReadOnlyList<(string Name, string Value)> header)
    {
        Scope = scope;
        FirstBar = firstBar;
        LastBar = lastBar;
        Hand = hand;
        Items = items;
        Header = header;
    }

    /// <summary>"selection" or "piece".</summary>
    public string Scope { get; }

    public int FirstBar { get; }

    public int LastBar { get; }

    /// <summary>The hand the range was read in, or null for both.</summary>
    public Hand? Hand { get; }

    /// <summary>The digest's plain fields (meter, key) in order.</summary>
    public IReadOnlyList<(string Name, string Value)> Header { get; }

    /// <summary>The facts, in order.</summary>
    internal IReadOnlyList<DigestItem> Items { get; }

    /// <summary>
    /// The digest of bars <paramref name="from"/> to <paramref name="to"/> (in one hand, or both): the meter and key, the
    /// strongest facts with their places, the chords, the Check flags, each hand's range and the tempo of those bars.
    /// </summary>
    public static FactsDigest OfRange(AssistantPiece piece, int from, int to, Hand? hand = null)
    {
        ArgumentNullException.ThrowIfNull(piece);
        RangeReading reading = piece.Read(from, to, hand);
        Words w = piece.Words;
        var header = new List<(string, string)> { ("meter", Meters(piece.Meter, from, to)) };
        if (reading.Motif.Key is { } key)
        {
            header.Add(("key", key.Key.NameIn(w)));
            header.Add(("keyCertainty", key.Own ? "musician" : ToolSchema.Camel(key.Certainty.ToString())));
        }

        var ids = new HashSet<string>(StringComparer.Ordinal);
        var items = new List<DigestItem>();
        items.AddRange(Ranked(reading.Facts).Select(fact => FactItem(fact, piece.Addresses, ids)));
        items.AddRange(reading.Harmony.Chords.Select(chord => ChordItem(chord, piece, reading, ids)));
        items.AddRange(ChecksIn(piece, from, to, ids, openOnly: false));
        items.AddRange(Lines(reading.NotesOf(piece.Notes), ids, w));
        items.AddRange(TempoItems(piece, ids, TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, piece.Meter.GetBar(to).Span.End)));
        return new FactsDigest("selection", from, to, hand, items, header);
    }

    /// <summary>
    /// The digest with its range before every id ("23-26.melody.range", "1-4.R.melody.range"): the same fact is told
    /// differently of other bars or of one hand, so a digest read beside the question's own never repeats its ids.
    /// </summary>
    internal FactsDigest NamedByRange()
    {
        string line = Hand is { } hand ? hand == Events.Hand.Right ? "R." : "L." : "";
        string range = string.Create(CultureInfo.InvariantCulture, $"{FirstBar}-{LastBar}.{line}");
        return new FactsDigest(Scope, FirstBar, LastBar, Hand, [.. Items.Select(item => item with { Id = range + item.Id })], Header);
    }

    /// <summary>Writes the digest as one JSON object: scope, bars, the header fields, the items by kind and "ids".</summary>
    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartObject();
        json.WriteString("scope", Scope);
        JsonBars.Write(json, (FirstBar, LastBar));
        json.WriteString("hand", Hand is { } hand ? ToolSchema.Camel(hand.ToString()) : "both");
        foreach ((string name, string value) in Header)
        {
            json.WriteString(name, value);
        }

        json.WriteStartArray("items");
        foreach (DigestItem item in Items)
        {
            item.Write(json);
        }

        json.WriteEndArray();
        json.WriteStartArray("ids");
        foreach (DigestItem item in Items)
        {
            json.WriteStringValue(item.Id);
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>The facts to list: the stream's main facts first, then the rest in the stream's order, at most <see cref="MaxFacts"/>.</summary>
    private static IEnumerable<MotifFact> Ranked(IReadOnlyList<MotifFact> facts)
    {
        IReadOnlyList<MotifFact> main = FactRanking.Main(facts);
        return main.Concat(FactRanking.InStream(facts).Where(fact => !main.Contains(fact))).Take(MaxFacts);
    }

    private static DigestItem FactItem(MotifFact fact, NoteAddressBook addresses, HashSet<string> ids) =>
        new(Unique(fact.Id, ids), ToolSchema.Camel(fact.Lens.ToString()), ToolSchema.Camel(fact.Certainty.ToString()), fact.Claim)
        {
            Doubt = fact.Doubt,
            Supports = Said(fact.Supports),
            Places = [.. fact.Places.Select(place => new DigestPlace(place.Label, [.. place.NoteIds.Select(addresses.TextOf).OfType<string>()]))],
        };

    /// <summary>What of the musician's an item stands on, in words, each once.</summary>
    private static string[] Said(IEnumerable<FactSupport> supports) => [.. supports.Select(static support => support.Text).Distinct(StringComparer.Ordinal)];

    private static DigestItem ChordItem(ChordSpan chord, AssistantPiece piece, RangeReading reading, HashSet<string> ids)
    {
        MetricPosition at = piece.Meter.ToPosition(chord.Span.Onset);
        MusicalKey spelling = reading.Motif.Key?.Key ?? MusicalKey.CMajor;
        string place = piece.Words.T($"bar {at.Bar}, beat {at.Beat}", $"такт {at.Bar}, доля {at.Beat}");
        return new DigestItem(
            Unique(string.Create(CultureInfo.InvariantCulture, $"chord.{at.Bar}.{at.Beat}"), ids),
            "chord",
            ToolSchema.Camel(chord.Certainty.ToString()),
            $"{chord.Symbol(spelling)}, {place}")
        {
            Doubt = chord.Doubt,
            Own = chord.Own is not null,
            Bars = (at.Bar, at.Bar),
            Places = [new DigestPlace(place, [.. chord.NoteIds.Select(piece.Addresses.TextOf).OfType<string>()])],
            Shows = chord.Symbol(spelling),
        }.WithChord(chord, reading.Motif.Key?.Key, spelling, piece.Words);
    }

    private static IEnumerable<DigestItem> ChecksIn(AssistantPiece piece, int from, int to, HashSet<string> ids, bool openOnly) => piece.Check
        .Where(flag => flag.Bar >= from && flag.Bar <= to && (!openOnly || !flag.Resolved))
        .OrderBy(static flag => flag.Bar).ThenBy(static flag => flag.Reason)
        .Select(flag => new DigestItem(
            Unique(string.Create(CultureInfo.InvariantCulture, $"check.{flag.Bar}.{ToolSchema.Camel(flag.Reason.ToString())}"), ids),
            "check",
            flag.Resolved ? "resolved" : "open",
            $"{CheckFlag.NameOf(flag.Reason, piece.Words)}, {piece.Words.T("bar", "такт")} {flag.Bar}")
        { Bars = (flag.Bar, flag.Bar) });

    /// <summary>Each hand's (or track's) notes in the range, or of the whole piece ("piece." before their ids): how many, the lowest and the highest.</summary>
    private static IEnumerable<DigestItem> Lines(IReadOnlyList<Note> notes, HashSet<string> ids, Words w, string of = "") => notes
        .GroupBy(static note => note.Hand is { } hand ? (hand.Value == Events.Hand.Right ? "R" : "L") : string.Create(CultureInfo.InvariantCulture, $"T{note.Track + 1}"))
        .OrderBy(static line => line.Key, StringComparer.Ordinal)
        .Select(line => new DigestItem(
            Unique($"{of}range.{line.Key}", ids),
            "range",
            line.Any(static note => note.Hand?.Attribution.Provenance == Provenance.Inferred) ? "inferred" : "detected",
            w.T(
                $"{line.Key}: {line.Count()} notes from {line.Min(static note => note.Pitch)} to {line.Max(static note => note.Pitch)}",
                $"{line.Key}: {w.Count(line.Count(), "note", "notes", "нота", "ноты", "нот")}, от {line.Min(static note => note.Pitch)} до {line.Max(static note => note.Pitch)}")));

    private static string Meters(MeterMap meter, int from, int to) =>
        string.Join(", ", Enumerable.Range(from, to - from + 1).Select(bar => meter.GetBar(bar).Signature.ToString()).Distinct(StringComparer.Ordinal));

    /// <summary>The id, or the id with "~2", "~3"… when the digest already lists it, so every id is listed once.</summary>
    private static string Unique(string id, HashSet<string> ids)
    {
        string unique = id;
        for (int copy = 2; !ids.Add(unique); copy++)
        {
            unique = string.Create(CultureInfo.InvariantCulture, $"{id}~{copy}");
        }

        return unique;
    }
}

/// <summary>A place an item names: its label and up to <see cref="FactsDigest.MaxPlaceNotes"/> note addresses.</summary>
internal sealed record DigestPlace(string Label, IReadOnlyList<string> Notes);

/// <summary>
/// One item of a digest: its id, kind (a fact's lens, "chord", "check", "range"; of the piece also "summary", "key", "form",
/// "tempo", "density", "newMaterial", "return", "chords", "cadence"; of a draft's place "place", "source",
/// "technique", "seam"), how sure it is and its line.
/// </summary>
internal sealed record DigestItem(string Id, string Kind, string Certainty, string Text)
{
    /// <summary>"Rests on recognised notes still to check in bar 5." when it does (#352).</summary>
    public string? Doubt { get; init; }

    /// <summary>The chord or the key is the musician's own, not one the app found (decision record 0046).</summary>
    public bool Own { get; init; }

    /// <summary>What the musician gave that the item stands on: «ваш аккорд, 13.», «ваша тональность» (<see cref="FactSupport.Text"/>).</summary>
    public IReadOnlyList<string> Supports { get; init; } = [];

    public IReadOnlyList<DigestPlace> Places { get; init; } = [];

    /// <summary>The bars the item is about, when it names bars rather than notes (a key, a section, a close, a chord, a flag); null otherwise.</summary>
    public (int From, int To)? Bars { get; init; }

    /// <summary>A section's letter ("A′"), so a question that names the section finds it; null for other items.</summary>
    public string? Label { get; init; }

    /// <summary>
    /// The words an answer shows where it links the item: "Am", "ля минор", "часть A", its bars as the screen writes them
    /// (<see cref="BarText"/>); null for a fact told in a sentence, which the answer tells in its own words.
    /// </summary>
    public string? Shows { get; init; }

    /// <summary>A chord item's chord as the Reference's chord card takes it, and its role in the key.</summary>
    public DigestChord? Chord { get; init; }

    /// <summary>A key item's key, as the Reference's keys take it.</summary>
    public MusicalKey? Key { get; init; }

    /// <summary>The item with its chord (<see cref="DigestChord.Of"/>).</summary>
    public DigestItem WithChord(ChordSpan chord, MusicalKey? key, MusicalKey spelling, Words words) => this with { Chord = DigestChord.Of(chord.Chord, key, spelling, words, chord.Own?.Root) };

    internal void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("id", Id);
        json.WriteString("kind", Kind);
        json.WriteString("certainty", Certainty);
        json.WriteString("text", Text);
        if (Own)
        {
            json.WriteBoolean("own", true);
        }

        if (Supports.Count > 0)
        {
            json.WriteStartArray("supports");
            foreach (string support in Supports)
            {
                json.WriteStringValue(support);
            }

            json.WriteEndArray();
        }

        if (Label is not null)
        {
            json.WriteString("label", Label);
        }

        if (Shows is not null)
        {
            json.WriteString("shows", Shows);
        }

        Chord?.Write(json);
        if (Key is { } key)
        {
            DigestChord.WriteKey(json, key);
        }

        if (Doubt is not null)
        {
            json.WriteString("doubt", Doubt);
        }

        if (Bars is { } bars)
        {
            JsonBars.Write(json, bars);
        }

        if (Places.Count > 0)
        {
            json.WriteStartArray("places");
            foreach (DigestPlace place in Places)
            {
                json.WriteStartObject();
                json.WriteString("label", place.Label);
                json.WriteStartArray("notes");
                foreach (string note in place.Notes.Take(FactsDigest.MaxPlaceNotes))
                {
                    json.WriteStringValue(note);
                }

                json.WriteEndArray();
                if (place.Notes.Count > FactsDigest.MaxPlaceNotes)
                {
                    json.WriteNumber("more", place.Notes.Count - FactsDigest.MaxPlaceNotes);
                }

                json.WriteEndObject();
            }

            json.WriteEndArray();
        }

        json.WriteEndObject();
    }
}

/// <summary>
/// A chord as the Reference's chord card takes it (reference.chord's "step", "alter" and "type") and, in a known key, its
/// step and function there as the key's card writes its chords ("numeral", "function", "functionName"), so the app can
/// open the chord's card where an answer names it.
/// </summary>
internal sealed record DigestChord(int Step, int Alter, string Type, MusicalKey? Key)
{
    /// <summary>"i", "V7": the chord's step in <see cref="Key"/>; null without a key.</summary>
    public string? Numeral { get; init; }

    public HarmonicFunction Function { get; init; }

    /// <summary>"тоника": <see cref="Function"/> in words; null without one.</summary>
    public string? FunctionName { get; init; }

    /// <summary>The chord spelled for <paramref name="spelling"/>, or its root as <paramref name="written"/> by the musician, as its symbol is; its step and function when <paramref name="key"/> is known.</summary>
    public static DigestChord Of(ChordLabel chord, MusicalKey? key, MusicalKey spelling, Words words, SpelledName? written = null)
    {
        // The root as the chord's symbol writes it (ChordLabel.SpelledIn), so the card opens on the chord the link names:
        // Für Elise's ♭II in A minor is B♭, not the A♯ the key signature alone would give.
        SpelledName root = written ?? chord.SpelledIn(spelling)[0];
        var digest = new DigestChord(root.Step, root.Alter, ChordReference.Id(chord.Type), key);
        if (key is not { } known)
        {
            return digest;
        }

        HarmonicFunction function = HarmonyAnalyzer.FunctionOf(chord, known);
        return digest with
        {
            Numeral = HarmonyAnalyzer.Numeral(chord, known),
            Function = function,
            FunctionName = function == HarmonicFunction.None ? null : HarmonyAnalyzer.FunctionName(function, words),
        };
    }

    /// <summary>"chord": {"step", "alter", "type", and in a key "key", "numeral", "function" and "functionName"?}.</summary>
    public void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject("chord");
        json.WriteNumber("step", Step);
        json.WriteNumber("alter", Alter);
        json.WriteString("type", Type);
        if (Key is { } key)
        {
            WriteKey(json, key);
            json.WriteString("numeral", Numeral);
            json.WriteString("function", Function.ToString().ToLowerInvariant());
            if (FunctionName is not null)
            {
                json.WriteString("functionName", FunctionName);
            }
        }

        json.WriteEndObject();
    }

    /// <summary>"key": {"fifths", "mode"}, as reference.key takes it.</summary>
    public static void WriteKey(Utf8JsonWriter json, MusicalKey key)
    {
        json.WriteStartObject("key");
        json.WriteNumber("fifths", key.Fifths);
        json.WriteString("mode", key.Mode == KeyMode.Minor ? "minor" : "major");
        json.WriteEndObject();
    }
}