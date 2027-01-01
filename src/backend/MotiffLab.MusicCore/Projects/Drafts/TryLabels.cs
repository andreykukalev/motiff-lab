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
        List<string> changes = recipe.Accompaniment is null ? [] : [words.Say("projects.try.accompanimentOnThePlacesChords")];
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
            changes.Add(words.Say("projects.try.notesChangedByYou"));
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
                : words.Say("projects.try.octavesUp", ("by", by), ("octavesUp", octaves > 0)));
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
        AccompanimentStyle.Boogie => words.Say("projects.try.boogieWoogie"),
        AccompanimentStyle.Stride => words.Say("projects.try.stride"),
        AccompanimentStyle.Alberti => words.Say("projects.try.albertiBass"),
        _ => words.Say("projects.try.chordsOn2And4"),
    };

    public static string WithoutOrnaments(Words words) => words.Say("projects.try.withoutOrnaments");

    public static string RhythmOnly(Words words) => words.Say("projects.try.onlyTheRhythm");

    public static string Pattern(TryPattern pattern, Words words) => pattern switch
    {
        TryPattern.Simpler => words.Say("projects.try.simpler"),
        TryPattern.LeftChords => words.Say("projects.try.leftHandInChords"),
        TryPattern.BassOctaves => words.Say("projects.try.bassInOctaves"),
        TryPattern.BassSingle => words.Say("projects.try.bassInSingleNotes"),
        _ => words.Say("projects.try.asWritten"),
    };

    public static string Rhythm(TryRhythm rhythm, Words words) => rhythm switch
    {
        TryRhythm.Earlier => words.Say("projects.try.anEighthEarlier"),
        TryRhythm.Later => words.Say("projects.try.anEighthLater"),
        TryRhythm.Swing => words.Say("projects.try.swing"),
        TryRhythm.Straight => words.Say("projects.try.even"),
        TryRhythm.Dotted => words.Say("projects.try.dotted"),
        TryRhythm.Longer => words.Say("projects.try.twiceAsLong"),
        TryRhythm.Shorter => words.Say("projects.try.twiceAsShort"),
        TryRhythm.OtherMeter => words.Say("projects.try.anotherMeter"),
        _ => words.Say("projects.try.asWritten"),
    };
}