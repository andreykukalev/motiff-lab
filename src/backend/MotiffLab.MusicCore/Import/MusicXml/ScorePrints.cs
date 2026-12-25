using System.Globalization;
using System.Xml;
using System.Xml.Linq;

using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>
/// How a MusicXML score is laid out on its paper, as its first part and its <c>defaults</c> tell: the measures that begin a
/// line and a page (<c>&lt;print new-system="yes"/&gt;</c>, <c>new-page</c>), each by index from 0 in order, and the size of
/// its notes. None of it for a score that cannot be read.
/// </summary>
/// <param name="Lines">The measures marked as beginning a line; the first measure only when the score marks it.</param>
/// <param name="Pages">The measures marked as beginning a page.</param>
/// <param name="Size">The size of the printed notes; null when the score does not tell.</param>
internal sealed record ScorePrints(IReadOnlyList<int> Lines, IReadOnlyList<int> Pages, NoteSize? Size)
{
    private static readonly XmlReaderSettings s_settings = new() { DtdProcessing = DtdProcessing.Ignore, XmlResolver = null, IgnoreComments = true };

    public static ScorePrints Of(byte[] xml)
    {
        List<int> lines = [], pages = [];
        NoteSize? size = null;
        try
        {
            using var stream = new MemoryStream(xml, writable: false);
            using var reader = XmlReader.Create(stream, s_settings);
            int measure = -1, depth = -1;
            while (!reader.EOF && !(reader.NodeType == XmlNodeType.EndElement && reader.LocalName == "part"))
            {
                if (reader.NodeType == XmlNodeType.Element && reader.LocalName == "defaults" && XNode.ReadFrom(reader) is XElement defaults)
                {
                    // ReadFrom leaves the reader on what follows the element.
                    size = SizeOf(defaults);
                    continue;
                }

                if (reader.NodeType == XmlNodeType.Element && reader.LocalName == "measure")
                {
                    (measure, depth) = (measure + 1, reader.Depth);
                }
                else if (reader.NodeType == XmlNodeType.Element && reader.LocalName == "print" && measure >= 0 && reader.Depth == depth + 1)
                {
                    Marked(reader, "new-system", measure, lines);
                    Marked(reader, "new-page", measure, pages);
                }

                reader.Read();
            }
        }
        catch (XmlException)
        {
            return new ScorePrints([], [], null);
        }

        return new ScorePrints(lines, pages, size);
    }

    /// <summary>Adds the measure to those that begin one, once, when the <c>print</c> the reader is on says so.</summary>
    private static void Marked(XmlReader print, string name, int measure, List<int> found)
    {
        if (print.GetAttribute(name) == "yes" && (found.Count == 0 || found[^1] != measure))
        {
            found.Add(measure);
        }
    }

    /// <summary>The height of a staff (40 tenths) and the length of a line (the page's width without its margins), in millimetres.</summary>
    private static NoteSize? SizeOf(XElement defaults)
    {
        XElement? page = Child(defaults, "page-layout");
        XElement? margins = page is null ? null : Child(page, "page-margins");
        double scale = Number(Child(defaults, "scaling"), "millimeters") / Number(Child(defaults, "scaling"), "tenths");
        double line = Number(page, "page-width") - Number(margins, "left-margin") - Number(margins, "right-margin");
        return NoteSize.Of(40 * scale, line * scale);
    }

    private static XElement? Child(XElement? parent, string name) => parent?.Elements().FirstOrDefault(element => element.Name.LocalName == name);

    private static double Number(XElement? parent, string name) =>
        double.TryParse(Child(parent, name)?.Value, NumberStyles.Float, CultureInfo.InvariantCulture, out double value) ? value : double.NaN;
}
