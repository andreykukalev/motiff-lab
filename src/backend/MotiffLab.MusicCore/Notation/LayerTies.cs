using System.Xml;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The ties whose two notes stand in different layers of a staff: a note held from one voice into another, in a bar or over
/// its line. Verovio joins a <c>@tie</c> only within a layer, so these are written as elements that name both notes by id.
/// </summary>
internal sealed class LayerTies
{
    private readonly HashSet<(string Note, int Piece)> _across = [];

    public LayerTies(IEnumerable<MeasurePlan> measures)
    {
        var tied = measures.SelectMany(static measure => measure.Parts).SelectMany(static part => part.Staves).Where(static staff => staff.Tab is null)
            .SelectMany(static staff => staff.Layers.SelectMany(static (layer, index) => layer.SelectMany(MeiWriter.Pieces).Select(piece => (Layer: index, Piece: piece))))
            .SelectMany(static item => item.Piece.Notes.Select((note, index) => (item.Layer, item.Piece.Chord.Notes[index].Note.Id, Note: note)))
            .Where(static item => item.Note.TieIn || item.Note.TieOut);
        foreach (var note in tied.GroupBy(static item => item.Id, StringComparer.Ordinal))
        {
            var pieces = note.OrderBy(static item => item.Note.Index).ToArray();
            foreach (var (from, to) in pieces.Zip(pieces.Skip(1)).Where(static pair => pair.First.Layer != pair.Second.Layer))
            {
                _across.Add((note.Key, from.Note.Index));
            }
        }
    }

    /// <summary>The note's ties that its own <c>@tie</c> tells: from the piece before and to the next in its layer.</summary>
    public (bool In, bool Out) Within(string id, NotePiece note) =>
        (note.TieIn && !_across.Contains((id, note.Index - 1)), note.TieOut && !_across.Contains((id, note.Index)));

    /// <summary>Writes the bar's ties into another layer, each in the bar it starts in.</summary>
    public void Write(XmlWriter xml, PartMeasure part)
    {
        foreach (ChordPiece piece in part.Staves.Where(static staff => staff.Tab is null).SelectMany(static staff => staff.Layers).SelectMany(static layer => layer).SelectMany(MeiWriter.Pieces))
        {
            foreach ((ShownNote shown, NotePiece note) in piece.Chord.Notes.Zip(piece.Notes).Where(item => _across.Contains((item.First.Note.Id, item.Second.Index))))
            {
                xml.WriteStartElement("tie", MeiWriter.MeiNamespace);
                xml.WriteAttributeString("startid", "#" + MeiWriter.ElementId(shown.Note.Id, note.Index));
                xml.WriteAttributeString("endid", "#" + MeiWriter.ElementId(shown.Note.Id, note.Index + 1));
                xml.WriteEndElement();
            }
        }
    }
}