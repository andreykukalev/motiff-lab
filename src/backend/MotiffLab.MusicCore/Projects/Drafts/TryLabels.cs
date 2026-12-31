using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>What is changed in a try, in the words of its row (canvas B-38, B-46): «левая рука аккордами, пунктир, в до миноре».</summary>
internal static class TryLabels
{
    /// <summary>The changes in the order they are laid (<see cref="TryMusic"/>); empty for a try still as the row it starts from.</summary>
    /// <param name="music">The try's own music, whose key a moved try is named by.</param>
    public static string Changes(TryRecipe recipe, SourceMusic music, Words words)
    {
        ArgumentNullException.ThrowIfNull(recipe);
        ArgumentNullException.ThrowIfNull(music);
        List<string> changes = recipe.Accompaniment is null ? [] : [words.T("accompaniment on the place's chords", "сопровождение по аккордам места")];
        if (recipe.Pattern != TryPattern.AsWritten)
        {
            changes.Add(Pattern(recipe.Pattern, words));
        }

        if (!recipe.Ornaments)
        {
            changes.Add(WithoutOrnaments(words));
        }

        if (recipe.Rhythm != TryRhythm.AsWritten)
        {
            changes.Add(Rhythm(recipe.Rhythm, words));
        }

        if (recipe.Edits.EditedIds.Any(id => recipe.Edits.Edits.First(edit => edit.NoteId == id).Before != recipe.Edits.Edits.Last(edit => edit.NoteId == id).After))
        {
            changes.Add(words.T("notes changed by you", "ноты изменены вами"));
        }

        if (recipe.RhythmOnly)
        {
            changes.Add(RhythmOnly(words));
        }

        // Twelve semitones are an octave, not another key.
        (int octaves, int semitones) = (recipe.Octave + (recipe.Semitones / 12), recipe.Semitones % 12);
        if (octaves != 0)
        {
            int by = Math.Abs(octaves);
            changes.Add(by == 1 ? DraftLabels.MovedTo(null, 12 * octaves, words)
                : words.T($"{by} octaves {(octaves > 0 ? "up" : "down")}", $"на {by} октавы {(octaves > 0 ? "выше" : "ниже")}"));
        }

        if (semitones != 0)
        {
            changes.Add(DraftLabels.MovedTo(music.Keys.Count > 0 ? TryMusic.KeyOf(music) : (MusicalKey?)null, semitones, words));
        }

        return string.Join(", ", changes);
    }

    /// <summary>The accompaniment's pattern as its try is called until the musician names it: «Буги-вуги».</summary>
    public static string Style(AccompanimentStyle style, Words words) => style switch
    {
        AccompanimentStyle.Boogie => words.T("Boogie-woogie", "Буги-вуги"),
        AccompanimentStyle.Stride => words.T("Stride", "Страйд"),
        AccompanimentStyle.Alberti => words.T("Alberti bass", "Альбертиев бас"),
        _ => words.T("Chords on 2 and 4", "Аккорды на 2 и 4"),
    };

    public static string WithoutOrnaments(Words words) => words.T("without ornaments", "без украшений");

    public static string RhythmOnly(Words words) => words.T("only the rhythm", "только ритм");

    public static string Pattern(TryPattern pattern, Words words) => pattern switch
    {
        TryPattern.Simpler => words.T("simpler", "проще"),
        TryPattern.LeftChords => words.T("left hand in chords", "левая рука аккордами"),
        TryPattern.BassOctaves => words.T("bass in octaves", "бас октавами"),
        TryPattern.BassSingle => words.T("bass in single notes", "бас одной нотой"),
        _ => words.T("as written", "как написано"),
    };

    public static string Rhythm(TryRhythm rhythm, Words words) => rhythm switch
    {
        TryRhythm.Earlier => words.T("an eighth earlier", "на восьмую раньше"),
        TryRhythm.Later => words.T("an eighth later", "на восьмую позже"),
        TryRhythm.Swing => words.T("swing", "свинг"),
        TryRhythm.Straight => words.T("even", "ровно"),
        TryRhythm.Dotted => words.T("dotted", "пунктир"),
        TryRhythm.Longer => words.T("twice as long", "вдвое длиннее"),
        TryRhythm.Shorter => words.T("twice as short", "вдвое короче"),
        TryRhythm.OtherMeter => words.T("another meter", "другой размер"),
        _ => words.T("as written", "как написано"),
    };
}