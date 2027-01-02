using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Guitar;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// What the app named a draft by, beside the name it wrote then (project file 29): the same name can be said in any language.
/// A draft the musician named has none, and neither has one of an earlier file: its name is never guessed at.
/// </summary>
internal abstract record GivenName
{
    /// <summary>The name in the language of <paramref name="words"/>; null where this build cannot say it.</summary>
    internal abstract string? Say(Words words);
}

/// <summary>A new draft by its number: «Черновик 2», "Draft 2".</summary>
internal sealed record NumberedName(int Number) : GivenName
{
    /// <summary>
    /// The name of a new draft of <paramref name="project"/>: one more than its drafts, the first number that names none of
    /// them in any language, so that two drafts do not come to one name when the language changes.
    /// </summary>
    internal static NumberedName Next(Project project)
    {
        Words[] languages = [.. Languages.Tags.Select(static tag => Words.For(tag))];
        HashSet<string> taken = [.. project.Drafts.SelectMany(draft => languages.Select(draft.NameIn))];
        var next = new NumberedName(project.Drafts.Count + 1);
        while (languages.Any(words => taken.Contains(next.Say(words))))
        {
            next = new NumberedName(next.Number + 1);
        }

        return next;
    }

    internal override string Say(Words words) => words.Say("projects.draft.draft", ("number", Number));
}

/// <summary>A draft of the whole piece in another key (<see cref="DraftLabels.MovedTo"/>): «В до миноре», "In C minor".</summary>
/// <param name="Key">The key it is in; null where the piece states none.</param>
internal sealed record MovedName(int Semitones, MusicalKey? Key) : GivenName
{
    internal override string Say(Words words) => Words.Capitalize(DraftLabels.MovedTo(Key, Semitones, words));
}

/// <summary>
/// A guitar draft by its version: «Гитара · мелодия и аккорды», "Guitar · melody and chords"; saved in another key, where it
/// is said as a draft in that key says it: «Гитара · мелодия · в до миноре».
/// </summary>
/// <param name="Semitones">How far it was moved; null for the piece's own key.</param>
/// <param name="Key">The key it was moved to; null when it was not, or where the piece states none.</param>
internal sealed record GuitarName(GuitarLevel Level, int? Semitones, MusicalKey? Key) : GivenName
{
    internal override string Say(Words words)
    {
        string what = Level switch
        {
            GuitarLevel.MelodyAndBass => words.Say("projects.guitarDraft.melodyAndBass"),
            GuitarLevel.MelodyAndChords => words.Say("projects.guitarDraft.melodyAndChords"),
            _ => words.Say("projects.guitarDraft.melody"),
        };
        string name = words.Say("projects.guitarDraft.guitar", ("what", what));
        return Semitones is { } moved ? $"{name} · {DraftLabels.MovedTo(Key, moved, words)}" : name;
    }
}

/// <summary>What this build cannot say, as the file held it: the name written is shown, and this is written back.</summary>
internal sealed record UnreadName(string Json) : GivenName
{
    internal override string? Say(Words words) => null;
}