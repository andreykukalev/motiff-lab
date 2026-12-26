using System.Xml.Linq;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>The clefs one part's <c>&lt;attributes&gt;</c> write; one of no pitch (percussion, tablature, none) is left out.</summary>
internal sealed class PartClefs
{
    public List<PartClef> Written { get; } = [];

    public void Read(XElement attributes, int measureIndex, QuarterFraction offset)
    {
        foreach (XElement clef in attributes.Elements("clef"))
        {
            if (UsualLine(XmlValues.Trimmed(clef.Element("sign")?.Value)) is not { } usual)
            {
                continue;
            }

            int staff = XmlValues.TryParseInt(clef.Attribute("number")?.Value, out int number) ? number : 1;
            int line = XmlValues.TryParseInt(clef.Element("line")?.Value, out int written) && written is >= 1 and <= 5 ? written : usual.Line;
            int octave = XmlValues.TryParseInt(clef.Element("clef-octave-change")?.Value, out int change) && change is >= -2 and <= 2 ? change : 0;
            Written.Add(new PartClef(measureIndex, offset, staff, usual.Sign, line, octave));
        }
    }

    /// <summary>The line a clef sits on when the file does not say; null for a sign that sets no pitch.</summary>
    private static (char Sign, int Line)? UsualLine(string? sign) => sign switch
    {
        "G" => ('G', 2),
        "F" => ('F', 4),
        "C" => ('C', 3),
        _ => null,
    };
}