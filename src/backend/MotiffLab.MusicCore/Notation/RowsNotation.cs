using System.Globalization;
using System.Xml.Linq;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>Music written on its own, to stand under other rows (<see cref="RowsNotation"/>).</summary>
/// <param name="Mei">Its notation, as <see cref="NotationGenerator"/> writes it.</param>
/// <param name="Bars">Each of its bars in order: its meter, its length, and the stretch of the first row it stands under.</param>
internal sealed record NotationRow(string Mei, IReadOnlyList<RowBar> Bars);

/// <summary>A bar of a row: how long it is, and where it begins and ends in the time all rows share.</summary>
internal readonly record struct RowBar(TimeSignature Signature, long Ticks, TickSpan At);

/// <summary>A row as written with the others.</summary>
/// <param name="IdPrefix">What its elements' ids begin with, its staves' too; the ids of its own notation follow.</param>
/// <param name="Staves">How many staves it has.</param>
/// <param name="Lines">For each bar, the id of the element at its right end: a bar line of its own, or the measure that ends there.</param>
internal sealed record WrittenRow(string IdPrefix, int Staves, IReadOnlyList<string> Lines);

/// <summary>
/// Writes several rows of music as one MEI document, each a set of staves of its own under the one before, so that the
/// engraving itself puts what sounds together on one vertical and gives a bar the width of its fullest row (the draft's
/// sheet, instruction of 29 December, part 3, «Как выравнивать»). A measure of the document runs between two bar lines all
/// rows share; a row with more bars there has the bar lines between them inside its layers.
/// </summary>
internal static class RowsNotation
{
    private static readonly XNamespace s_mei = MeiWriter.MeiNamespace;
    private static readonly XName s_id = XNamespace.Xml + "id";

    /// <summary>The attributes that name another element by its id.</summary>
    private static readonly string[] s_references = ["startid", "endid", "sameas"];

    /// <summary>The document of the rows and how each is written in it. Only the notes, clefs and signatures of a row are taken, never its marks of playing.</summary>
    public static (string Mei, IReadOnlyList<WrittenRow> Rows) Write(IReadOnlyList<NotationRow> rows)
    {
        ArgumentOutOfRangeException.ThrowIfZero(rows.Count);
        RowParts[] parts = new RowParts[rows.Count];
        int staves = 0;
        for (int index = 0; index < rows.Count; index++)
        {
            parts[index] = new RowParts(rows[index], $"r{MeiWriter.Number(index)}_", staves);
            staves += parts[index].Staves;
        }

        long[] cuts = Cuts(rows);
        var section = new XElement(s_mei + "section");
        for (int measure = 0; measure < cuts.Length; measure++)
        {
            if (measure > 0 && parts.SelectMany(part => part.Changes(cuts[measure])).ToArray() is { Length: > 0 } changes)
            {
                section.Add(new XElement(s_mei + "scoreDef", new XElement(s_mei + "staffGrp", changes)));
            }

            string id = "m" + MeiWriter.Number(measure);
            long end = measure + 1 < cuts.Length ? cuts[measure + 1] : long.MaxValue;
            var written = parts.Select(part => part.Between(cuts[measure], end, id)).ToArray();
            section.Add(new XElement(s_mei + "measure", new XAttribute(s_id, id), new XAttribute("n", measure + 1), new XAttribute("metcon", "false"), written.SelectMany(static row => row.Staves), written.SelectMany(static row => row.Ties)));
        }

        XDocument document = parts[0].Document;
        XElement score = document.Descendants(s_mei + "score").Single();
        score.ReplaceNodes(new XElement(s_mei + "scoreDef", new XElement(s_mei + "staffGrp", parts.Select(static part => part.Group))), section);
        return ("<?xml version=\"1.0\" encoding=\"UTF-8\"?>" + document.ToString(SaveOptions.DisableFormatting), [.. parts.Select(static part => part.Written)]);
    }

    /// <summary>Where the document's measures begin: the places where a bar begins in every row that still goes on.</summary>
    private static long[] Cuts(IReadOnlyList<NotationRow> rows) =>
        [.. rows.SelectMany(static row => row.Bars).Select(static bar => bar.At.Onset.Value).Distinct().Order()
            .Where(at => !rows.Any(row => row.Bars.Any(bar => bar.At.Onset.Value < at && at < bar.At.End.Value)))];

    /// <summary>One row's own document, read bar by bar, its staves numbered and its ids named for the whole.</summary>
    private sealed class RowParts
    {
        private readonly NotationRow _row;
        private readonly string _prefix;
        private readonly int _above;
        private readonly XElement[] _measures;
        private readonly string?[] _keySignatures;
        private readonly string[] _lines;

        public RowParts(NotationRow row, string prefix, int above)
        {
            (_row, _prefix, _above) = (row, prefix, above);
            Document = XDocument.Parse(row.Mei);
            foreach (XAttribute named in Document.Descendants().Attributes().ToArray())
            {
                if (named.Name == s_id)
                {
                    named.Value = prefix + named.Value;
                }
                else if (s_references.Contains(named.Name.LocalName, StringComparer.Ordinal))
                {
                    named.Value = "#" + prefix + named.Value.TrimStart('#');
                }
            }

            XElement score = Document.Descendants(s_mei + "score").Single();
            XElement start = score.Element(s_mei + "scoreDef")!;
            XElement[] definitions = [.. start.Descendants(s_mei + "staffDef")];
            Staves = definitions.Length;
            _measures = [.. score.Descendants(s_mei + "measure").Take(row.Bars.Count)];
            _lines = new string[_measures.Length];
            _keySignatures = KeySignatures(start, _measures);
            foreach (XElement definition in definitions)
            {
                definition.SetAttributeValue("n", Numbered(definition));
                definition.Add(Meter(row.Bars[0].Signature), new XAttribute("keysig", _keySignatures[0] ?? "0"));
            }

            Group = new XElement(s_mei + "staffGrp", start.Element(s_mei + "staffGrp")!.Elements());
        }

        public XDocument Document { get; }

        public int Staves { get; }

        /// <summary>The row's staves with their clefs, first key and first meter.</summary>
        public XElement Group { get; }

        public WrittenRow Written => new(_prefix, Staves, _lines);

        /// <summary>The key and meter that change where a measure of the document begins; nothing where neither does.</summary>
        public IEnumerable<XElement> Changes(long at)
        {
            int bar = Enumerable.Range(0, _measures.Length).FirstOrDefault(index => _row.Bars[index].At.Onset.Value == at);
            XAttribute[] changed = bar == 0 ? [] : [.. MeterChange(bar), .. KeyChange(bar)];
            return changed.Length == 0 ? [] : Enumerable.Range(1, Staves).Select(staff => new XElement(s_mei + "staffDef", new XAttribute("n", _above + staff), changed.Select(static each => new XAttribute(each))));
        }

        /// <summary>The row's bars that begin in a measure of the document, on its staves, and the ties written between their layers; no staves where the row is over.</summary>
        public (XElement[] Staves, XElement[] Ties) Between(long from, long to, string measure)
        {
            int[] bars = [.. Enumerable.Range(0, _measures.Length).Where(index => _row.Bars[index].At.Onset.Value >= from && _row.Bars[index].At.Onset.Value < to)];
            if (bars.Length == 0)
            {
                return ([], []);
            }

            foreach (int bar in bars)
            {
                _lines[bar] = bar == bars[^1] ? measure : $"{_prefix}line-{MeiWriter.Number(bar)}";
            }

            XElement[] staves = [.. Enumerable.Range(1, Staves).Select(staff => new XElement(s_mei + "staff", new XAttribute(s_id, $"{_prefix}staff{MeiWriter.Number(staff)}-{measure}"), new XAttribute("n", _above + staff), Layers(bars, staff, _row.Bars[bars[0]].At.Onset.Value - from)))];
            return (staves, [.. bars.SelectMany(bar => _measures[bar].Elements(s_mei + "tie"))]);
        }

        /// <param name="late">How long after the measure its first bar begins: a shorter upbeat ends with the longer.</param>
        private IEnumerable<XElement> Layers(int[] bars, int staff, long late)
        {
            var written = bars.ToDictionary(static bar => bar, bar => _measures[bar].Elements(s_mei + "staff").Single(each => (int)each.Attribute("n")! == staff).Elements(s_mei + "layer").ToDictionary(static layer => (int)layer.Attribute("n")!));
            int first = written.Values.SelectMany(static layers => layers.Keys).DefaultIfEmpty(1).Min();
            foreach (int number in written.Values.SelectMany(static layers => layers.Keys).Distinct().Order())
            {
                var layer = new XElement(s_mei + "layer", new XAttribute("n", number), late > 0 ? Values(bars[0], late, "space") : null);
                foreach (int bar in bars)
                {
                    if (bar != bars[0])
                    {
                        // Named once, on the row's top staff: the same line runs through its other staves and layers.
                        layer.Add(new XElement(s_mei + "barLine", new XAttribute("form", "single"), staff == 1 && number == first ? new XAttribute(s_id, _lines[bar - 1]) : null));
                        layer.Add(Signatures(bar));
                    }

                    layer.Add(written[bar].TryGetValue(number, out XElement? own) ? Filled(own, bar, bars.Length > 1) : Values(bar, _row.Bars[bar].Ticks, "space"));
                }

                yield return layer;
            }
        }

        /// <summary>A layer's elements; the rest of a whole bar as rests of its length where the measure holds more bars than it.</summary>
        private IEnumerable<XElement> Filled(XElement layer, int bar, bool several) =>
            layer.Elements().SelectMany(element => several && element.Name == s_mei + "mRest" ? Values(bar, _row.Bars[bar].Ticks, "rest") : [element]);

        private IEnumerable<XElement> Values(int bar, long ticks, string name)
        {
            TimeSignature signature = _row.Bars[bar].Signature;
            return BarValues.Decompose(0, ticks, new ValueGrid(0, FeltPulse.Ticks(signature), BarValues.Middle(signature))).Select(value =>
                new XElement(s_mei + name, new XAttribute("dur", value.Dur), value.Dots > 0 ? new XAttribute("dots", value.Dots) : null));
        }

        /// <summary>The key and meter that change inside a measure of the document.</summary>
        private IEnumerable<XElement> Signatures(int bar)
        {
            if (KeyChange(bar).FirstOrDefault() is { } key)
            {
                yield return new XElement(s_mei + "keySig", new XAttribute("sig", key.Value));
            }

            if (MeterChange(bar) is { Length: > 0 })
            {
                TimeSignature signature = _row.Bars[bar].Signature;
                yield return new XElement(s_mei + "meterSig", new XAttribute("count", signature.Numerator), new XAttribute("unit", signature.Denominator));
            }
        }

        private XAttribute[] MeterChange(int bar) => _row.Bars[bar].Signature == _row.Bars[bar - 1].Signature ? [] : Meter(_row.Bars[bar].Signature);

        private XAttribute[] KeyChange(int bar) => _keySignatures[bar] == _keySignatures[bar - 1] ? [] : [new XAttribute("keysig", _keySignatures[bar] ?? "0")];

        private static XAttribute[] Meter(TimeSignature signature) => [new XAttribute("meter.count", signature.Numerator), new XAttribute("meter.unit", signature.Denominator)];

        private int Numbered(XElement definition) => _above + int.Parse(definition.Attribute("n")!.Value, CultureInfo.InvariantCulture);

        /// <summary>The key signature in force in each bar.</summary>
        private static string?[] KeySignatures(XElement start, XElement[] measures)
        {
            string? key = start.Attribute("keysig")?.Value;
            return [.. measures.Select(measure =>
            {
                XElement? change = measure.ElementsBeforeSelf().LastOrDefault(static each => each.Name.LocalName is "measure" or "scoreDef");
                key = change?.Name.LocalName == "scoreDef" ? change.Attribute("keysig")?.Value ?? key : key;
                return key;
            })];
        }
    }
}