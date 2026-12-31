using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade.Sessions;

/// <summary>
/// The changes of one try's notes taken back, for «Вернуть отменённое» (canvas B-31), kept while the piece is open and never
/// in the file. They can be put back only on the changes they were taken from: any other change of the try made since, its rhythm too, lets them go.
/// </summary>
internal sealed class TryNotesUndone
{
    private readonly Stack<NoteEdit> _undone = new();

    /// <summary>The try whose changes were taken back, and what was left of them.</summary>
    private (string Draft, string Try, TryRecipe Left)? _of;

    /// <summary>The change taken back last from the try that is <paramref name="recipe"/> now; null when none can be put back.</summary>
    public NoteEdit? Next(string draft, string of, TryRecipe recipe) => _of == (draft, of, recipe) && _undone.TryPeek(out NoteEdit? edit) ? edit : null;

    /// <summary>Keeps the last of the notes' changes of <paramref name="recipe"/> as it is taken back.</summary>
    public void Keep(string draft, string of, TryRecipe recipe)
    {
        if (_of != (draft, of, recipe))
        {
            _undone.Clear();
        }

        _undone.Push(recipe.Edits.Edits[^1]);
        _of = (draft, of, recipe with { Edits = recipe.Edits.Undo() });
    }

    /// <summary>The change taken back last was put back, giving <paramref name="recipe"/>.</summary>
    public void PutBack(string draft, string of, TryRecipe recipe)
    {
        _undone.Pop();
        _of = (draft, of, recipe);
    }
}