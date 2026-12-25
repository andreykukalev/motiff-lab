using System.Xml.Linq;

using MotiffLab.MusicCore.Import.MusicXml;

namespace MotiffLab.MusicCore.Import.Scan;

/// <summary>
/// How a scanned page is laid out, written into its merged score where the engine whose bars it has did not say (decision
/// record 0047): the bars that begin a line, from the systems the page's evidence found them in, and the size of the notes.
/// </summary>
internal static class ScanPaper
{
    /// <summary>The width of the paper a scan is taken to be of, in millimetres: A4, as an image does not say. Only the notes' size against their line counts.</summary>
    private const double PaperWidth = 210;

    /// <summary>Marks the score with what the evidence tells of the paper.</summary>
    /// <param name="root">The page's score.</param>
    /// <param name="evidence">What was found on the page.</param>
    /// <param name="barOf">The bar of the evidence each measure of the score is, by index; null where it was not found.</param>
    public static void Mark(XElement root, ScanEvidence evidence, Func<int, int?> barOf)
    {
        List<XElement> parts = [.. root.Elements("part")];
        if (!root.Descendants("print").Any(static print => (string?)print.Attribute("new-system") == "yes"))
        {
            foreach (int first in LineStarts(evidence, barOf, parts[0].Elements("measure").Count()))
            {
                parts.ForEach(part => part.Elements("measure").ElementAt(first).AddFirst(PrintedPaper.LineStart()));
            }
        }

        if (SizeOf(evidence) is { } size && root.Element("defaults")?.HasElements != true)
        {
            root.Element("defaults")?.Remove();
            root.Element("part-list")?.AddBeforeSelf(size);
        }
    }

    /// <summary>The measures each system begins with; none when a system has no bar of the score, as its line would run on into the next.</summary>
    private static List<int> LineStarts(ScanEvidence evidence, Func<int, int?> barOf, int measures)
    {
        List<int> starts = [];
        int system = -1;
        for (int measure = 0; measure < measures; measure++)
        {
            int on = barOf(measure) is { } bar ? evidence.Bars[bar].System : system;
            if (on > system || measure == 0)
            {
                starts.Add(measure);
            }

            system = Math.Max(on, system);
        }

        return starts.Count == evidence.Bars.Select(static bar => bar.System).Distinct().Count() ? starts : [];
    }

    /// <summary>The page's size as MusicXML <c>defaults</c>, forty tenths the height of a staff; null when the evidence gives no image or boxes.</summary>
    private static XElement? SizeOf(ScanEvidence evidence)
    {
        double[] spaces = [.. evidence.Bars.SelectMany(static bar => bar.Spaces.Values).Where(static space => space > 0).Order()];
        ScanBox[] boxes = [.. evidence.Bars.Select(static bar => bar.Box).OfType<ScanBox>()];
        if (evidence.Image is not { Width: > 0 } image || spaces.Length == 0 || boxes.Length == 0)
        {
            return null;
        }

        ScanBox notes = new(boxes.Min(static box => box.Left), boxes.Min(static box => box.Top), boxes.Max(static box => box.Right), boxes.Max(static box => box.Bottom));
        return new PrintedPaper(image.Width, image.Height, spaces[spaces.Length / 2], PaperWidth / image.Width)
        {
            Margins = (notes.Left, image.Width - notes.Right, notes.Top, image.Height - notes.Bottom),
        }.Defaults();
    }
}
