using System.Xml;

namespace MotiffLab.MusicCore.Notation;

/// <summary>The score's repeat signs, endings and double and final bar lines (<see cref="RepeatSigns"/>) in the MEI <see cref="MeiWriter"/> writes.</summary>
internal static class MeiRepeats
{
    /// <summary>Ends the <c>ending</c> the bar before stands in, where its bracket does not go on over <paramref name="measure"/>.</summary>
    public static void WriteEndingEnd(XmlWriter xml, MeasurePlan? previous, MeasurePlan measure)
    {
        if (previous?.Ending is { } ending && ending != measure.Ending)
        {
            xml.WriteEndElement();
        }
    }

    /// <summary>Opens the <c>ending</c> the bars under a bracket stand in, at the first: its number as the score has it, no hook where the bracket is open or cut.</summary>
    public static void WriteEndingStart(XmlWriter xml, MeasurePlan? previous, MeasurePlan measure)
    {
        if (measure.Ending is not { } bracket || bracket == previous?.Ending)
        {
            return;
        }

        xml.WriteStartElement("ending", MeiWriter.MeiNamespace);
        if (bracket.Ending.Label is { } label)
        {
            xml.WriteAttributeString("label", bracket.IsCutBefore ? $"({label})" : label);
        }

        if (bracket.IsCutBefore)
        {
            xml.WriteAttributeString("lstartsym", "none");
        }

        if (bracket.IsCutAfter || !bracket.Ending.IsClosed)
        {
            xml.WriteAttributeString("lendsym", "none");
        }
    }

    /// <summary>The repeat signs at a bar's own bar lines and a double or final line at its end, attributes of its <c>measure</c>.</summary>
    public static void WriteSigns(XmlWriter xml, MeasurePlan measure)
    {
        if (measure.RepeatStart)
        {
            xml.WriteAttributeString("left", "rptstart");
        }

        if (measure.RepeatEnd)
        {
            xml.WriteAttributeString("right", "rptend");
        }
        else if (measure.EndLine is { } line)
        {
            xml.WriteAttributeString("right", line == BarLine.Final ? "end" : "dbl");
        }
    }
}