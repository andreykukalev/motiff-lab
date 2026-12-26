using System.Xml;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// Writes a bar's fermatas (<see cref="ControlEvents.Fermatas"/>): over the note itself, a whole note's middle too, and over
/// the rest of a whole bar; over another rest, which has no id, at its beat.
/// </summary>
internal static class MeiFermatas
{
    public static void Write(XmlWriter xml, Bar bar, PartMeasure part)
    {
        foreach (FermataPlan fermata in part.Controls.Fermatas)
        {
            xml.WriteStartElement("fermata", MeiWriter.MeiNamespace);
            xml.WriteAttributeString("staff", MeiWriter.Number(fermata.Staff));
            xml.WriteAttributeString("place", fermata.Below ? "below" : "above");
            Element[] layers = [.. part.Staves[fermata.Staff - part.FirstStaff].Layers.SelectMany(static layer => layer)];
            if (layers.SelectMany(MeiWriter.Pieces).FirstOrDefault(piece => piece.Start == fermata.At && !piece.IsGrace) is { } note)
            {
                xml.WriteAttributeString("startid", "#" + MeiWriter.PieceId(note.Chord, note.Index));
            }
            else if (fermata.At == bar.Span.Onset.Value && layers.OfType<MeasureRest>().FirstOrDefault()?.Id is { } rest)
            {
                xml.WriteAttributeString("startid", "#" + rest);
            }
            else
            {
                xml.WriteAttributeString("tstamp", MeiWriter.Beat(bar, fermata.At));
            }

            xml.WriteEndElement();
        }
    }
}