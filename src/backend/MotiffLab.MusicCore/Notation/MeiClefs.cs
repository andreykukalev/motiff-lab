using System.Xml;

using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// Writes the clefs a score prints (<see cref="StaffPlan.PrintedClef"/>, <see cref="StaffPlan.ClefChanges"/>). One that
/// takes another's place in a bar is a <c>clef</c> among the elements of a layer, before the first that starts where it
/// stands; the staff's other layers name it by <c>sameas</c>, as Verovio needs to set their notes by it too, unseen.
/// </summary>
internal sealed class MeiClefs(StaffMeasure staff, int number)
{
    private int _layer;

    /// <summary>How many of the bar's clefs the layer has written.</summary>
    private int _written;

    /// <summary>The clef a staff's definition begins with.</summary>
    public static void WriteFirst(XmlWriter xml, MusicXmlClef clef)
    {
        xml.WriteAttributeString("lines", "5");
        WriteAttributes(xml, clef, "clef.");
    }

    /// <summary>Begins the staff's layer at <paramref name="layer"/>.</summary>
    public void Start(int layer) => (_layer, _written) = (layer, 0);

    /// <summary>Writes the clefs that stand before an element.</summary>
    public void WriteBefore(XmlWriter xml, Element element) => Write(xml, element.Start);

    /// <summary>Writes the clefs that stand after the layer's last element.</summary>
    public void WriteRest(XmlWriter xml) => Write(xml, long.MaxValue);

    private void Write(XmlWriter xml, long upTo)
    {
        for (; _written < staff.Clefs.Length && staff.Clefs[_written].At.Value <= upTo; _written++)
        {
            MusicXmlClef clef = staff.Clefs[_written];
            string id = $"clef-{MeiWriter.Number(number)}-{clef.At.Value.ToString(System.Globalization.CultureInfo.InvariantCulture)}";
            xml.WriteStartElement("clef", MeiWriter.MeiNamespace);
            if (Shown(clef) == _layer)
            {
                xml.WriteAttributeString("xml", "id", null, id);
                WriteAttributes(xml, clef, "");
            }
            else
            {
                xml.WriteAttributeString("sameas", "#" + id);
            }

            xml.WriteEndElement();
        }
    }

    /// <summary>
    /// The layer that shows the clef: one with a note or a rest that starts where it stands, where its place in the layer is its
    /// place in time; else the first written.
    /// </summary>
    private int Shown(MusicXmlClef clef)
    {
        int struck = staff.Layers.FindIndex(layer => layer.Exists(element => StartsAt(element, clef.At.Value)));
        return struck >= 0 ? struck : staff.Layers.FindIndex(layer => layer.Count > 0);
    }

    private static bool StartsAt(Element element, long at) => element switch
    {
        Beamed beam => beam.Elements.Any(inner => StartsAt(inner, at)),
        TupletGroup tuplet => tuplet.Elements.Any(inner => StartsAt(inner, at)),
        MeasureRest => false,
        _ => element.Start == at,
    };

    private static void WriteAttributes(XmlWriter xml, MusicXmlClef clef, string named)
    {
        xml.WriteAttributeString(named + "shape", clef.Sign.ToString());
        xml.WriteAttributeString(named + "line", MeiWriter.Number(clef.Line));
        if (clef.Octave != 0)
        {
            // An octave is written 8, two 15.
            xml.WriteAttributeString(named + "dis", Math.Abs(clef.Octave) == 1 ? "8" : "15");
            xml.WriteAttributeString(named + "dis.place", clef.Octave < 0 ? "below" : "above");
        }
    }
}