using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Facade.Sessions;

/// <summary>
/// The changes of one try's notes taken back, for «Вернуть отменённое» (canvas B-31), kept while the piece is open and never
/// in the file. They can be put back only on the changes they were taken from: any other change made since lets them go.
/// </summary>
internal sealed class TryNotesUndone
{
    private readonly Stack<NoteEdit> _undone = new();

    /// <summary>The try whose changes were taken back, and what was left of them.</summary>
    private (string Draft, string Try, NoteEditLog Left)? _of;

    /// <summary>The change taken back last from the try whose changes are <paramref name="edits"/> now; null when none can be put back.</summary>
    public NoteEdit? Next(string draft, string of, NoteEditLog edits) => _of == (draft, of, edits) && _undone.TryPeek(out NoteEdit? edit) ? edit : null;

    /// <summary>Keeps the last of <paramref name="edits"/> as it is taken back.</summary>
    public void Keep(string draft, string of, NoteEditLog edits)
    {
        if (_of != (draft, of, edits))
        {
            _undone.Clear();
        }

        _undone.Push(edits.Edits[^1]);
        _of = (draft, of, edits.Undo());
    }

    /// <summary>The change taken back last was put back, giving <paramref name="edits"/>.</summary>
    public void PutBack(string draft, string of, NoteEditLog edits)
    {
        _undone.Pop();
        _of = (draft, of, edits);
    }
}
