using System.Xml;

using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The guitar's part of the MEI (decision record 0038, <see cref="FrettedNotation"/>): the clefs, the tablature as
/// Verovio 6.3 engraves it (a <c>tabGrp</c> of notes with <c>tab.course</c> and <c>tab.fret</c>, spaces for rests and a
/// tied note's later pieces) and the chord names over the top staff.
/// </summary>
internal static partial class MeiWriter
{
    /// <summary>A staff's lines and clef: five lines with a treble (an 8 below for the guitar's) or bass clef, six for tablature, or one for a rhythm.</summary>
    private static void WriteClef(XmlWriter xml, Clef clef)
    {
        if (clef == Clef.Rhythm)
        {
            // Verovio 6.3 sets E4 on the one line of a percussion clef: every stroke of RhythmLine is written there.
            xml.WriteAttributeString("lines", "1");
            xml.WriteAttributeString("clef.shape", "perc");
            return;
        }

        if (clef == Clef.Tab)
        {
            xml.WriteAttributeString("lines", "6");
            xml.WriteAttributeString("notationtype", "tab.guitar");
            xml.WriteAttributeString("clef.shape", "TAB");
            xml.WriteAttributeString("clef.line", "5");
            return;
        }

        xml.WriteAttributeString("lines", "5");
        xml.WriteAttributeString("clef.shape", clef == Clef.Bass ? "F" : "G");
        xml.WriteAttributeString("clef.line", clef == Clef.Bass ? "4" : "2");
        if (clef == Clef.Treble8)
        {
            // @oct stays the sounding pitch; Verovio writes the notes an octave higher on the staff.
            xml.WriteAttributeString("clef.dis", "8");
            xml.WriteAttributeString("clef.dis.place", "below");
        }
    }

    /// <summary>An element in the tablature: a chord's frets where it is struck, a space elsewhere; beams and tuplets only with the note values drawn.</summary>
    private static void WriteTabElement(XmlWriter xml, Element element, FrettedNotation tab)
    {
        switch (element)
        {
            case MeasureRest:
                xml.WriteStartElement("mSpace", MeiNamespace);
                xml.WriteEndElement();
                break;

            case TupletGroup tuplet:
                xml.WriteStartElement("tuplet", MeiNamespace);
                xml.WriteAttributeString("num", Number(tuplet.Span.Num));
                xml.WriteAttributeString("numbase", Number(tuplet.Span.NumBase));
                xml.WriteAttributeString("num.visible", tab.DurationSymbols ? "true" : "false");
                xml.WriteAttributeString("bracket.visible", tab.DurationSymbols ? "true" : "false");
                WriteTabElements(xml, tuplet.Elements, tab);
                xml.WriteEndElement();
                break;

            case Beamed beam when tab.DurationSymbols:
                xml.WriteStartElement("beam", MeiNamespace);
                WriteTabElements(xml, beam.Elements, tab);
                xml.WriteEndElement();
                break;

            case Beamed beam:
                WriteTabElements(xml, beam.Elements, tab);
                break;

            case ChordPiece { IsGrace: true }:
                break;

            case ChordPiece piece when piece.Notes.Any(static note => !note.TieIn):
                WriteTabGroup(xml, piece, tab);
                break;

            default:
                // A rest, or a tied note's later piece: the string rings on, nothing is struck.
                xml.WriteStartElement("space", MeiNamespace);
                WriteDuration(xml, element);
                xml.WriteEndElement();
                break;
        }
    }

    private static void WriteTabElements(XmlWriter xml, IEnumerable<Element> elements, FrettedNotation tab)
    {
        foreach (Element element in elements)
        {
            WriteTabElement(xml, element, tab);
        }
    }

    /// <summary>A chord struck (a group of one note or more): each note's fret on its string, its id with <see cref="FrettedNotation.TabIdPrefix"/>.</summary>
    private static void WriteTabGroup(XmlWriter xml, ChordPiece piece, FrettedNotation tab)
    {
        ShownNote[] notes = piece.Chord.Notes;
        xml.WriteStartElement("tabGrp", MeiNamespace);
        // The group's id is never a note's: "tab-c_" and its first note's id, as a chord's on the staff.
        WriteId(xml, FrettedNotation.TabIdPrefix + "c_" + notes[0].Note.Id, piece.Index);
        WriteDuration(xml, piece);
        if (tab.DurationSymbols)
        {
            xml.WriteStartElement("tabDurSym", MeiNamespace);
            xml.WriteEndElement();
        }

        for (int index = 0; index < notes.Length; index++)
        {
            if (piece.Notes[index].TieIn || !tab.Places.TryGetValue(notes[index].Note.Id, out TabPlace place))
            {
                continue;
            }

            SpelledPitch spelled = piece.Spellings[index];
            xml.WriteStartElement("note", MeiNamespace);
            WriteId(xml, FrettedNotation.TabIdPrefix + notes[index].Note.Id, piece.Notes[index].Index);
            xml.WriteAttributeString("pname", s_stepNames[spelled.Step]);
            xml.WriteAttributeString("oct", Number(spelled.Octave));
            if (spelled.Alter != 0)
            {
                xml.WriteAttributeString("accid.ges", Accidental(spelled.Alter));
            }

            xml.WriteAttributeString("tab.course", Number(place.Course));
            xml.WriteAttributeString("tab.fret", Number(place.Fret));
            xml.WriteEndElement();
        }

        xml.WriteEndElement();
    }

    /// <summary>The bar's chord names over the top staff, marked inferred, so the app can show them as the engine's.</summary>
    private static void WriteSymbols(XmlWriter xml, MeasurePlan measure)
    {
        foreach (ChordSymbol symbol in measure.Symbols)
        {
            xml.WriteStartElement("harm", MeiNamespace);
            xml.WriteAttributeString("staff", Number(measure.TempoStaff));
            xml.WriteAttributeString("place", "above");
            xml.WriteAttributeString("tstamp", Beat(measure.Bar, symbol.At.Value));
            xml.WriteAttributeString("type", "inferred");
            xml.WriteStartElement("rend", MeiNamespace);
            xml.WriteAttributeString("fontstyle", "italic");
            xml.WriteString(symbol.Text);
            xml.WriteEndElement();
            xml.WriteEndElement();
        }
    }
}