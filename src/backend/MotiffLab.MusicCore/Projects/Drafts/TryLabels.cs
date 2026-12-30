using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>What is changed in a try, in the words of its row (canvas B-38, B-46): «бас октавами, пунктир, в до миноре».</summary>
internal static class TryLabels
{
    /// <summary>The changes in the order they are laid (<see cref="TryMusic"/>); empty for a try still as the row it starts from.</summary>
    /// <param name="music">The try's own music, whose key a moved try is named by.</param>
    public static string Changes(TryRecipe recipe, SourceMusic music, Words words)
    {
        ArgumentNullException.ThrowIfNull(recipe);
        ArgumentNullException.ThrowIfNull(music);
        List<string> changes = [];
        if (recipe.Pattern != TryPattern.AsWritten)
        {
            changes.Add(Pattern(recipe.Pattern, words));
        }

        if (recipe.Rhythm != TryRhythm.AsWritten)
        {
            changes.Add(Rhythm(recipe.Rhythm, words));
        }

        if (recipe.Octave != 0)
        {
            int by = Math.Abs(recipe.Octave);
            changes.Add(by == 1 ? DraftLabels.MovedTo(null, 12 * recipe.Octave, words)
                : words.T($"{by} octaves {(recipe.Octave > 0 ? "up" : "down")}", $"на {by} октавы {(recipe.Octave > 0 ? "выше" : "ниже")}"));
        }

        if (recipe.Semitones != 0)
        {
            changes.Add(DraftLabels.MovedTo(music.Keys.Count > 0 ? TryMusic.KeyOf(music) : (MusicalKey?)null, recipe.Semitones, words));
        }

        return string.Join(", ", changes);
    }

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
        TryRhythm.Dotted => words.T("dotted", "пунктир"),
        TryRhythm.Longer => words.T("twice as long", "вдвое длиннее"),
        TryRhythm.Shorter => words.T("twice as short", "вдвое короче"),
        TryRhythm.OtherMeter => words.T("another meter", "другой размер"),
        _ => words.T("as written", "как написано"),
    };
}