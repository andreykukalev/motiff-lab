using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A change «Изменить пробу» shows, over the try's other changes.</summary>
/// <param name="Reason">Why the notes cannot take it, in the musician's words; null when they can.</param>
/// <param name="Music">What the try would be with it; null when they cannot.</param>
internal sealed record TryOffer<T>(T Change, string? Reason, SourceMusic? Music);

/// <summary>What «Изменить пробу» can do with a row of the draft (canvas B-30, B-46): each change tried over the others the row has. Pure; nothing is changed.</summary>
internal sealed class TryOffers
{
    /// <summary>The meters «Другой размер» offers, but for the one the notes are in.</summary>
    private static readonly TimeSignature[] s_meters = [new(2, 4), new(3, 4), new(4, 4), new(3, 8), new(6, 8), new(9, 8), new(12, 8)];

    private readonly SourceMusic _start;
    private readonly Words _words;

    public TryOffers(TryRecipe recipe, SourceMusic start, Words words)
    {
        ArgumentNullException.ThrowIfNull(recipe);
        ArgumentNullException.ThrowIfNull(start);
        (Recipe, _start, _words) = (recipe, start, words);
        TimeSignature[] here = [.. TryMusic.Base(start, recipe, words).Bars.Select(static bar => bar.Signature).Distinct()];
        Meters = [.. s_meters.Where(meter => here is not [var only] || only != meter).OrderBy(meter => here.Length > 0 && here[0].Denominator == meter.Denominator ? 0 : 1)];
    }

    public TryRecipe Recipe { get; }

    /// <summary>The other meters, those of the same beat first.</summary>
    public IReadOnlyList<TimeSignature> Meters { get; }

    public IReadOnlyList<TryOffer<TryPattern>> Patterns() => [.. Enum.GetValues<TryPattern>().Select(pattern => Tried(pattern, Recipe with { Pattern = pattern }, TryLabels.Pattern(pattern, _words)))];

    public IReadOnlyList<TryOffer<TryRhythm>> Rhythms() => [.. Enum.GetValues<TryRhythm>().Select(rhythm => Tried(rhythm, InRhythm(rhythm), TryLabels.Rhythm(rhythm, _words)))];

    /// <summary>«Только ритм» on, whether it is now or not.</summary>
    public TryOffer<bool> RhythmOnly() => Tried(true, Recipe with { RhythmOnly = true }, TryLabels.RhythmOnly(_words));

    /// <summary>«Украшения» off, whether they are now or not.</summary>
    public TryOffer<bool> WithoutOrnaments() => Tried(false, Recipe with { Ornaments = false }, TryLabels.WithoutOrnaments(_words));

    /// <summary>Whether the try can go one octave and one semitone further each way: −1 and 1.</summary>
    public (bool Down, bool Up) Octaves() => (Moves(-1, 0), Moves(1, 0));

    /// <inheritdoc cref="Octaves"/>
    public (bool Down, bool Up) Semitones() => (Moves(0, -1), Moves(0, 1));

    /// <summary>The try's key as the piece states it, moved with the try; null where it states none.</summary>
    public MusicalKey? Key() => _start.Keys.Count > 0 && Tried(0, new TryRecipe(Recipe.From) { Accompaniment = Recipe.Accompaniment, Semitones = Recipe.Semitones }).Music is { } moved ? TryMusic.KeyOf(moved) : null;

    /// <summary>The recipe with another rhythm, in the meter it has or the first offered.</summary>
    private TryRecipe InRhythm(TryRhythm rhythm) => Recipe with { Rhythm = rhythm, Meter = rhythm == TryRhythm.OtherMeter ? Recipe.Meter ?? Meters[0] : null };

    private bool Moves(int octave, int semitones) =>
        Math.Abs(Recipe.Octave + octave) <= TryRecipe.MaxOctaves && Math.Abs(Recipe.Semitones + semitones) <= TryRecipe.MaxSemitones
        && Tried(0, Recipe with { Octave = Recipe.Octave + octave, Semitones = Recipe.Semitones + semitones }).Reason is null;

    /// <param name="named">The change in words, as its row names it: a refusal of its own leaves them out, one of another change the row has says whose it is.</param>
    private TryOffer<T> Tried<T>(T change, TryRecipe recipe, string? named = null)
    {
        try
        {
            TryNotes.Keep(Recipe, recipe, _words);
            return new TryOffer<T>(change, null, TryMusic.Of(_start, recipe, _words));
        }
        catch (InvalidOperationException refused)
        {
            return new TryOffer<T>(change, refused is TryRefusedException own && own.Change == named ? own.Why : refused.Message, null);
        }
    }
}