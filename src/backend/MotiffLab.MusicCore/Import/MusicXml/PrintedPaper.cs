using System.Globalization;
using System.Xml.Linq;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>
/// The paper of a page read, as the score written from it says it and <see cref="ScorePrints"/> reads it back: the page's
/// size, the margins around its notes and the space between two staff lines, all in one unit, points or pixels.
/// </summary>
/// <param name="Millimetres">How many millimetres one unit is.</param>
internal sealed record PrintedPaper(double Width, double Height, double Space, double Millimetres)
{
    /// <summary>The margins around the notes: left, right, top and bottom.</summary>
    public required (double Left, double Right, double Top, double Bottom) Margins { get; init; }

    /// <summary>The mark of a measure that begins a line.</summary>
    public static XElement LineStart() => new("print", new XAttribute("new-system", "yes"));

    /// <summary>The <c>defaults</c> of a score: the lengths in tenths, forty the height of a staff.</summary>
    public XElement Defaults()
    {
        XElement Tenths(string name, double length) => new(name, (length * 10 / Space).ToString("0.##", CultureInfo.InvariantCulture));
        return new("defaults",
            new XElement("scaling", new XElement("millimeters", (4 * Space * Millimetres).ToString("0.####", CultureInfo.InvariantCulture)), new XElement("tenths", "40")),
            new XElement("page-layout", Tenths("page-height", Height), Tenths("page-width", Width),
                new XElement("page-margins", Tenths("left-margin", Margins.Left), Tenths("right-margin", Margins.Right), Tenths("top-margin", Margins.Top), Tenths("bottom-margin", Margins.Bottom))));
    }
}
