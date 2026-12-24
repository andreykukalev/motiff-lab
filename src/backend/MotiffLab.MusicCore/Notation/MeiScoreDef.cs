using System.Xml;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>What a <c>scoreDef</c> of the MEI (<see cref="MeiWriter"/>) says of the whole score: the meter, the key and where the endings' brackets stand.</summary>
internal static class MeiScoreDef
{
    /// <summary>The first one's attributes; the caller writes the staves in it.</summary>
    public static void WriteStart(XmlWriter xml, List<MeasurePlan> measures)
    {
        WriteMeter(xml, measures[0].Bar.Signature);
        WriteKey(xml, measures[0].Fifths);
        if (measures.Exists(static measure => measure.Ending is not null))
        {
            // One bracket over the top staff, not one over each part or ossia.
            xml.WriteAttributeString("ending.rend", "top");
        }
    }

    /// <summary>The meter and key that change between two bars; nothing where neither does.</summary>
    public static void WriteChange(XmlWriter xml, MeasurePlan previous, MeasurePlan measure)
    {
        bool meterChanged = previous.Bar.Signature != measure.Bar.Signature;
        bool keyChanged = previous.Fifths != measure.Fifths;
        if (!meterChanged && !keyChanged)
        {
            return;
        }

        xml.WriteStartElement("scoreDef", MeiWriter.MeiNamespace);
        if (meterChanged)
        {
            WriteMeter(xml, measure.Bar.Signature);
        }

        if (keyChanged)
        {
            WriteKey(xml, measure.Fifths);
        }

        xml.WriteEndElement();
    }

    private static void WriteMeter(XmlWriter xml, TimeSignature signature)
    {
        xml.WriteAttributeString("meter.count", MeiWriter.Number(signature.Numerator));
        xml.WriteAttributeString("meter.unit", MeiWriter.Number(signature.Denominator));
    }

    private static void WriteKey(XmlWriter xml, int fifths) => xml.WriteAttributeString("keysig", fifths switch
    {
        0 => "0",
        > 0 => $"{MeiWriter.Number(fifths)}s",
        _ => $"{MeiWriter.Number(-fifths)}f",
    });
}