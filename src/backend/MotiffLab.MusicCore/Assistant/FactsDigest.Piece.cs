using System.Globalization;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>
/// The digest of the whole piece (assistant option A, item 2): the facts music-core already computed for the piece, each with
/// an id an answer can cite and the bars it is about, so a question about the piece is answered from them without reading
/// it in ranges. Only the engine's facts: no notes, and nothing of the musician's phrases, which the context tells as theirs
/// (decision record 0045, section 3).
/// </summary>
public sealed partial class FactsDigest
{
    /// <summary>The densest bars the piece's digest lists, the densest first.</summary>
    internal const int MaxDenseBars = 5;

    /// <summary>The most chords a section's line names, the ones held over most bars first.</summary>
    internal const int MaxSectionChords = MainChords.Max;

    /// <summary>
    /// The digest of the whole piece: its bars and meters; the keys; the map's summary line; the sections of the form with
    /// the sections they share material with; the tempo; each hand's range; the densest bars; the bars of new material; the
    /// openings that come back; the chords of each section; the closes; the open Check flags.
    /// </summary>
    public static FactsDigest OfPiece(AssistantPiece piece)
    {
        ArgumentNullException.ThrowIfNull(piece);
        Words w = piece.Words;
        PieceDna dna = piece.Map();
        OwnSupports supports = piece.Supports;
        var shown = BarText.OnScreen(w, piece.Meter);
        var ids = new HashSet<string>(StringComparer.Ordinal);
        List<DigestItem> items = [.. MapItems(dna, supports, ids, w), .. TempoItems(piece, ids), .. Lines(piece.Notes, ids, w, "piece."), .. DenseItems(dna.Density, ids, shown)];
        items.AddRange(NewMaterialItems(dna.NewMaterialBars, ids, shown));
        items.AddRange(ReturnItems(dna.Ideas, piece.Doubt, ids, shown));
        items.AddRange(ChordItems(dna, supports, ids, w));
        items.AddRange(dna.Cadences.Select(cadence => CadenceItem(cadence.Bar, cadence.Kind == CloseKind.Full, ids, shown) with { Supports = Said(cadence.Supports) }));
        items.AddRange(ChecksIn(piece, piece.FirstBar, piece.LastBar, ids, openOnly: true));
        return new FactsDigest("piece", piece.FirstBar, piece.LastBar, null, items, [("meter", Meters(piece.Meter, piece.FirstBar, piece.LastBar))]);
    }

    /// <summary>The map's keys, its summary line and the sections of the form.</summary>
    private static IEnumerable<DigestItem> MapItems(PieceDna dna, OwnSupports supports, HashSet<string> ids, Words w)
    {
        foreach ((DnaKey key, int index) in dna.Keys.Select(static (key, index) => (key, index)))
        {
            yield return new DigestItem(
                Unique(string.Create(CultureInfo.InvariantCulture, $"key.{index + 1}"), ids),
                "key",
                key.KeyInferred || key.ModeInferred ? "inferred" : "detected",
                $"{key.Key.NameIn(w)}, {w.Bars(key.FirstBar, key.LastBar)}")
            { Bars = (key.FirstBar, key.LastBar), Shows = key.Key.NameIn(w), Key = key.Key, Own = key.Own };
        }

        if (dna.Summary.Length > 0)
        {
            yield return new DigestItem(Unique("summary", ids), "summary", "inferred", dna.Summary)
            {
                // It names the keys and counts the stops.
                Supports = Said([.. dna.Keys.Any(static key => key.Own) ? new[] { supports.Key } : [], .. dna.Cadences.SelectMany(static stop => stop.Supports)]),
            };
        }

        foreach (DnaSection section in dna.Form)
        {
            yield return SectionItem(section, dna.Form, ids, w);
        }
    }

    /// <summary>"A′, bars 78–105, shares material with A (bars 0–8)": the section and the others of its letter (<see cref="DnaSection.SharesWith"/>).</summary>
    private static DigestItem SectionItem(DnaSection section, IReadOnlyList<DnaSection> form, HashSet<string> ids, Words w)
    {
        string[] shared = [.. form.Where(other => section.SharesWith.Contains(other.Id)).Select(other => $"{other.Label} ({w.Bars(other.FirstBar, other.LastBar)})")];
        string shares = shared.Length == 0 ? "" : w.T($", shares material with {w.Joined(shared)}", $", общий материал с {w.Joined(shared)}");
        return new DigestItem(Unique($"form.{section.Id}", ids), "form", "inferred", $"{section.Label}, {w.Bars(section.FirstBar, section.LastBar)}{shares}")
        {
            Bars = (section.FirstBar, section.LastBar),
            Label = section.Label,
            Shows = w.T($"section {section.Label}", $"часть {section.Label}"),
        };
    }

    /// <summary>
    /// The tempo facts the Insights stream shows (<see cref="TempoProfile.Facts"/>): the usual tempo and range, then each
    /// change; of the whole piece (piece.tempo.*), or of the bars starting within <paramref name="within"/>, a selection's
    /// (here.tempo.*, so an answer about the selection does not read as about the piece).
    /// </summary>
    private static IEnumerable<DigestItem> TempoItems(AssistantPiece piece, HashSet<string> ids, TickSpan? within = null)
    {
        if (TempoProfile.OfPiece(piece.Piece, within) is not { } profile)
        {
            return [];
        }

        IReadOnlyList<MotifFact> facts = profile.Facts(piece.Words);
        return facts.Select((fact, index) => new DigestItem(Unique(within is null ? fact.Id : SelectionTempoId(fact.Id), ids), "tempo", ToolSchema.Camel(fact.Certainty.ToString()), fact.Text)
        {
            Bars = index == 0 ? null : (profile.Changes[index - 1].FirstBar, profile.Changes[index - 1].LastBar),
        });
    }

    /// <summary>piece.tempo.profile as a selection's here.tempo.profile, piece.tempo.change.N as here.tempo.change.N.</summary>
    private static string SelectionTempoId(string id) => $"here.{id["piece.".Length..]}";

    /// <summary>The <see cref="MaxDenseBars"/> bars with the most notes starting per beat, the densest first (the map's density lane).</summary>
    private static IEnumerable<DigestItem> DenseItems(IReadOnlyList<DnaBarLevel> density, HashSet<string> ids, BarText shown)
    {
        Words w = shown.Words;
        DnaBarLevel[] densest = [.. density.Where(static level => level.Value > 0).OrderByDescending(static level => level.Value).ThenBy(static level => level.Bar).Take(MaxDenseBars)];
        return densest.Select((level, index) =>
        {
            string perBeat = level.Value == Math.Floor(level.Value)
                ? w.Count((int)level.Value, "note", "notes", "нота", "ноты", "нот")
                : w.T($"{w.Decimal((decimal)level.Value)} notes", $"{w.Decimal((decimal)level.Value)} ноты");
            string rank = index == 0 ? w.T("the densest", "самый плотный") : w.T($"among the {densest.Length} densest", $"среди {densest.Length} самых плотных");
            return new DigestItem(
                Unique(string.Create(CultureInfo.InvariantCulture, $"density.{level.Bar}"), ids),
                "density",
                "detected",
                w.T($"Bar {level.Bar}, {rank}: {perBeat} per beat", $"Такт {level.Bar}, {rank}: {perBeat} на долю"))
            { Bars = (level.Bar, level.Bar), Shows = shown.Run(level.Bar, level.Bar) };
        });
    }

    /// <summary>Each run of bars whose line repeats no earlier bar (<see cref="PieceDna.NewMaterialBars"/>), by its first bar.</summary>
    private static IEnumerable<DigestItem> NewMaterialItems(IReadOnlyList<int> bars, HashSet<string> ids, BarText shown) =>
        Words.Runs(bars).Select(run => new DigestItem(
            Unique(string.Create(CultureInfo.InvariantCulture, $"new.{run.First}"), ids),
            "newMaterial",
            "inferred",
            shown.Words.T($"new material in {shown.Words.Bars(run.First, run.Last)}", $"новый материал: {shown.Words.Bars(run.First, run.Last)}"))
        { Bars = run, Shows = shown.Run(run.First, run.Last) });

    /// <summary>"the opening in bar 9 is heard again: bars 47, 91": where the piece's openings come back (<see cref="PieceDna.Ideas"/>), each opening by its first bar.</summary>
    private static IEnumerable<DigestItem> ReturnItems(IReadOnlyList<DnaIdea> ideas, NoteDoubt doubt, HashSet<string> ids, BarText shown) =>
        ideas.Select(idea =>
        {
            Words w = shown.Words;
            string[] places = [.. idea.Occurrences.Where(static place => place.Kind != OccurrenceKind.Original)
                .Select(place => Words.Range(place.FirstBar, place.LastBar) + (place.Transposition == 0 ? "" : w.T(" at another pitch", " на другой высоте")))];
            return new DigestItem(
                Unique(string.Create(CultureInfo.InvariantCulture, $"return.{idea.FirstBar}"), ids),
                "return",
                doubt.BarsOf(idea.Occurrences.SelectMany(static place => place.NoteIds)).Count > 0 ? "uncertain" : "inferred",
                w.T("the opening ", "начало ") + w.InBars(idea.FirstBar, idea.LastBar) + w.T(" is heard again: ", " звучит ещё: ") + w.Bars(string.Join(", ", places), places.Length == 1 && !places[0].Contains('–', StringComparison.Ordinal)))
            { Bars = (idea.FirstBar, idea.LastBar), Shows = shown.Run(idea.FirstBar, idea.LastBar) };
        });

    /// <summary>"полная каденция в такте 8": the close, shown as «полная каденция в 8.» where an answer links it.</summary>
    private static DigestItem CadenceItem(int bar, bool full, HashSet<string> ids, BarText shown)
    {
        Words w = shown.Words;
        string close = full ? w.T("full close", "полная каденция") : w.T("half close", "половинная каденция");
        return new DigestItem(Unique(string.Create(CultureInfo.InvariantCulture, $"cadence.{bar}"), ids), "cadence", "inferred", $"{close} {w.InBars(bar, bar)}")
        { Bars = (bar, bar), Shows = $"{close} {shown.In([bar], 1)}" };
    }

    /// <summary>
    /// The chords of each section (of the whole piece without a form), as the map's harmony lane holds them, one a bar: each
    /// chord with its step and how many bars hold it, the most held first (<see cref="MainChords.Held"/>, the map's rule; here
    /// the uncertain ones too, the digest marking every chord inferred), at most <see cref="MaxSectionChords"/>.
    /// </summary>
    private static IEnumerable<DigestItem> ChordItems(PieceDna dna, OwnSupports supports, HashSet<string> ids, Words w)
    {
        IEnumerable<(string Id, string? Label, int From, int To)> stretches = dna.Form.Count > 0
            ? dna.Form.Select(static section => (section.Id, (string?)section.Label, section.FirstBar, section.LastBar))
            : [("piece", null, dna.FirstBar, dna.LastBar)];
        foreach ((string id, string? label, int from, int to) in stretches)
        {
            DnaChord[] bars = [.. dna.Harmony.Where(chord => chord.Bar >= from && chord.Bar <= to)];
            IReadOnlyList<MainChord> held = MainChords.Held(bars);
            if (held.Count == 0)
            {
                continue;
            }

            string chords = string.Join(", ", held.Take(MaxSectionChords).Select(static chord => string.Create(CultureInfo.InvariantCulture, $"{chord.Symbol} ({chord.Degree}) {chord.Bars.Count}")));
            string more = held.Count > MaxSectionChords ? w.T($", and {held.Count - MaxSectionChords} more", $" и ещё {held.Count - MaxSectionChords}") : "";
            string of = label is null ? w.T("the piece", "пьесы") : w.T($"section {label}", $"части {label}");
            yield return new DigestItem(
                Unique($"chords.{id}", ids),
                "chords",
                "inferred",
                w.T($"Chords of {of} ({w.Bars(from, to)}), bars each: {chords}{more}", $"Аккорды {of} ({w.Bars(from, to)}), тактов у каждого: {chords}{more}"))
            {
                Bars = (from, to),
                Supports = Said([.. bars.Select(static chord => chord.Own).OfType<OwnChord>().Select(chord => supports.Of(chord.Span)), .. dna.Keys.Any(key => key.Own && key.FirstBar <= to && key.LastBar >= from) ? new[] { supports.Key } : []]),
            };
        }
    }
}