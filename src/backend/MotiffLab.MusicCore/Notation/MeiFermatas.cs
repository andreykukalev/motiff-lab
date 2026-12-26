using System.Xml;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>Writes a bar's fermatas (<see cref="ControlEvents.Fermatas"/>): over the note itself, a whole note's middle too; over a rest, which has no id, at its beat.</summary>
internal static class MeiFermatas
{
    public static void Write(XmlWriter xml, Bar bar, PartMeasure part)
    {
        foreach (FermataPlan fermata in part.Controls.Fermatas)
        {
            xml.WriteStartElement("fermata", MeiWriter.MeiNamespace);
            xml.WriteAttributeString("staff", MeiWriter.Number(fermata.Staff));
            xml.WriteAttributeString("place", fermata.Below ? "below" : "above");
            ChordPiece? held = part.Staves[fermata.Staff - part.FirstStaff].Layers.SelectMany(static layer => layer).SelectMany(MeiWriter.Pieces)
                .FirstOrDefault(piece => piece.Start == fermata.At && !piece.IsGrace);
            if (held is not null)
            {
                xml.WriteAttributeString("startid", "#" + MeiWriter.PieceId(held.Chord, held.Index));
            }
            else
            {
                xml.WriteAttributeString("tstamp", MeiWriter.Beat(bar, fermata.At));
            }

            xml.WriteEndElement();
        }
    }
}