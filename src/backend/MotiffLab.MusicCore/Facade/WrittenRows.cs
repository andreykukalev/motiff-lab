using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>Music as a row of a sheet (<see cref="RowsNotation"/>) as its own view writes it: the draft's and that of two places side by side.</summary>
internal static class WrittenRows
{
    /// <summary>The row of <paramref name="music"/>, with the <paramref name="keys"/> and <paramref name="clefs"/> it stands in.</summary>
    public static NotationRow Of(SourceMusic music, IEnumerable<KeyChange> keys, IReadOnlyList<RowBar> bars, TransposedSpelling? spelling, PrintedNotation? clefs)
    {
        bool heard = Transcribed.AreHeard(music.Notes);
        int first = music.Meter.FirstBarNumber;
        return new NotationRow(
            NotationGenerator.Generate(
                music.Notes, music.Meter, keys, music.End, asHeard: heard, bars: new BarRange(first, first + bars.Count - 1), spelling: spelling,
                printed: clefs, recording: heard).Mei,
            bars);
    }

    /// <summary>The id of a note's element in the row; those of what it is tied to begin with it and «-».</summary>
    public static string ElementOf(Note note, WrittenRow laid) => laid.IdPrefix + MeiWriter.ElementId(note.Id, 0);
}