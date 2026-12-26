using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Notation;

/// <summary>A voice of the score in a bar while it is planned.</summary>
internal sealed class PrintedVoicePlan
{
    /// <summary>The notes as printed.</summary>
    public List<ShownNote> Notes { get; } = [];

    public List<(ShownNote Note, MusicXmlWrittenNote Piece, bool TieIn, bool TieOut)> Pieces { get; } = [];

    public List<MusicXmlRest> Rests { get; } = [];

    /// <summary>The score's spaces.</summary>
    public List<PrintedItem> Items { get; } = [];

    /// <summary>Notes corrected or added, written by the generator's rules.</summary>
    public List<ShownNote> Generated { get; } = [];

    /// <summary>A note of the voice is held into another in the bar, so the generator, which writes a note whole, cannot write this one alone.</summary>
    public bool Shares { get; set; }

    /// <summary>A note of the score is no longer in the voice.</summary>
    public bool Changed { get; set; }

    /// <summary>Whether a note of the voice sounds while <paramref name="note"/> does.</summary>
    public bool Sounds(ShownNote note) => Notes.Concat(Generated).Any(other => other.Note.Span.Onset < note.Note.Span.End && note.Note.Span.Onset < other.Note.Span.End);
}