using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What a hint says: what it is like, with «похоже», and what that stands on, in a line. Never a percent (brief 7.1 rule 13).</summary>
internal readonly record struct HintWords(string Text, string Why);

/// <summary>The words of the hints (<see cref="RecordingHints"/>; canvas ZV-19 to ZV-23), each only of what the hint holds.</summary>
internal sealed partial record RecordingHints
{
    /// <summary>The basses named in the line, and the notes of the scale told as missing; more say nothing at a glance.</summary>
    private const int MostBasses = 6;
    private const int MostMissing = 2;

    /// <summary>The key the notes are spelled in: the home's, with none C major, whose black keys are the usual ones.</summary>
    public MusicalKey Spelling => Home is { Keys: [var key, ..] } ? key : MusicalKey.CMajor;

    /// <summary>The pitch class of the home; null while it is unclear or not to be told.</summary>
    public int? Tonic => Home is { Keys: [var key, ..] } home && (home.Own || home.Rivals.Count == 0) ? key.TonicPitchClass : null;

    /// <summary>The names of the twelve pitch classes as the hints write them.</summary>
    public IReadOnlyList<string> NamesIn(Words words) => [.. Enumerable.Range(0, 12).Select(pitchClass => Name(pitchClass, words))];

    /// <summary>«Похоже, между D и G, около 3 октав».</summary>
    public HintWords? RegionIn(Words words)
    {
        if (Region is not { } region)
        {
            return null;
        }

        int octaves = (int)Math.Round((region.High - region.Low) / 12.0, MidpointRounding.AwayFromZero);
        string size = octaves == 0
            ? words.Say("analysis.recordingHintsWords.lessThanAnOctave")
            : words.Say("analysis.recordingHintsWords.aboutOctaves", ("octaves", octaves));
        string why = words.Say("analysis.recordingHintsWords.aroundTheLowestAndThe");
        string echo = region.Doubtful is { } key
            ? words.Say("analysis.recordingHintsWords.oneLiesFarFromThe", ("key", Name(key, words)))
            : "";
        return new HintWords(words.Say("analysis.recordingHintsWords.probablyBetweenAnd", ("low", Name(region.Low, words)), ("high", Name(region.High, words)), ("size", size)), why + echo);
    }

    /// <summary>«Похоже, E»; of several struck at once the lowest and the highest.</summary>
    public HintWords? FirstIn(Words words) => First switch
    {
        [] => null,
        [var only] => new HintWords(
            words.Say("analysis.recordingHintsWords.probably", ("only", Name(only, words))),
            words.Say("analysis.recordingHintsWords.theSegmentStartsWithOne")),
        [var low, .., var high] => new HintWords(
            words.Say("analysis.recordingHintsWords.probablyAtTheBottomOn", ("low", Name(low, words)), ("high", Name(high, words))),
            words.Say("analysis.recordingHintsWords.theSegmentStartsWithSeveral")),
    };

    /// <summary>«Звучат 7 клавиш из 12. Похоже на ля минор», or both homes where the ear cannot tell.</summary>
    public HintWords? HomeIn(Words words)
    {
        if (Home is not { } home)
        {
            return null;
        }

        int count = home.Classes.Count;
        string sound = words.Say("analysis.recordingHintsWords.keysOf12Sound", ("count", count));
        return home switch
        {
            { Own: true, Keys: [var key, ..] } => new HintWords(words.Say("analysis.recordingHintsWords.homeIs", ("sound", sound), ("tonicOf", TonicOf(key, words))), words.Say("analysis.recordingHintsWords.youNamedItSo")),
            { Keys: [] } => new HintWords(words.Say("analysis.recordingHintsWords.theHomeIsUnclear", ("sound", sound)), LongerIn(words)),
            { Rivals: [var one, var other] } => new HintWords(
                words.Say("analysis.recordingHintsWords.theHomeIsUnclearOr", ("sound", sound), ("tonicOf", TonicOf(one, words)), ("tonicOf2", TonicOf(other, words))),
                words.Say("analysis.recordingHintsWords.thereIsNoBassHere", ("noBassCount", Bass.Count == 0))),
            { Keys: [var key, _] } => new HintWords(
                words.Say("analysis.recordingHintsWords.probablyHomeIsMajorOr", ("sound", sound), ("tonicOf", TonicOf(key, words))),
                WhyIn(home, key, words)),
            _ => new HintWords(words.Say("analysis.recordingHintsWords.soundProbably", ("sound", sound), ("first", home.Keys[0].NameIn(words))), WhyIn(home, home.Keys[0], words)),
        };
    }

    /// <summary>«Похоже, в басу по очереди A, E, A», or that the musician named what is there.</summary>
    public HintWords? BassIn(Words words)
    {
        if (Basses is not { } basses)
        {
            return null;
        }

        string named = basses.Named ? words.Say("analysis.recordingHintsWords.whatYouNamedYourselfStays") : "";
        if (basses.Places.Count == 0)
        {
            return new HintWords(words.Say("analysis.recordingHintsWords.youNamedTheChordsHere"), named);
        }

        // Two alike come one after another only about a place the musician named, and are told once.
        string[] names = [.. basses.Places.Where((place, index) => index == 0 || basses.Places[index - 1].Key % 12 != place.Key % 12).Select(place => Name(place.Key, words))];
        string touch = words.Say("analysis.recordingHintsWords.aTouchOfABass");
        return new HintWords(
            names is [var only]
                ? words.Say("analysis.recordingHintsWords.probablyInTheBass", ("only", only))
                : words.Say("analysis.recordingHintsWords.probablyInTheBassIn", ("names", words.Listed(names, MostBasses, ", ", " "))),
            named.Length == 0 ? touch : $"{touch} {named}");
    }

    /// <summary>«Похоже на аккорд E: E, G♯, B.», or that only the bass is heard.</summary>
    public string ChordIn(HintBass bass, Words words)
    {
        if (bass.Chord is not { } chord)
        {
            return words.Say("analysis.recordingHintsWords.theChordOverIsUnclear", ("key", Name(bass.Key, words)));
        }

        string tones = string.Join(", ", chord.SpelledIn(Spelling).Select(tone => tone.Name(words.Notes)));
        return words.Say("analysis.recordingHintsWords.probablyTheChord", ("symbol", chord.Symbol(Spelling)), ("tones", tones));
    }

    /// <summary>What a key stands on: the bass that comes to its home, a minor's raised seventh, the notes of its scale that do not sound.</summary>
    private static string WhyIn(HintHome home, MusicalKey key, Words words)
    {
        var parts = new List<string>();
        if (home.Homes > 0)
        {
            parts.Add(home.Homes > 1
                ? words.Say("analysis.recordingHintsWords.theBassComesBackTo", ("tonicOf", TonicOf(key, words)))
                : words.Say("analysis.recordingHintsWords.theBassTouches", ("tonicOf", TonicOf(key, words))));
        }

        int leading = (key.TonicPitchClass + 11) % 12;
        if (key.Mode == KeyMode.Minor && home.Classes.Contains(leading))
        {
            string name = key.Spell(60 + leading, words);
            parts.Add(words.Say("analysis.recordingHintsWords.soundsBesideIt", ("name", name)));
        }

        string why = parts.Count > 0 ? $"{Words.Capitalize(string.Join(", ", parts))}." : words.Say("analysis.recordingHintsWords.theKeysHeardFitIt");
        string[] missing = [.. KeyReference.ScaleOf(key, key.Mode == KeyMode.Major ? ScaleForm.Major : ScaleForm.NaturalMinor)
            .Where(tone => !home.Classes.Contains(tone.PitchClass)).Select(tone => tone.Name(words.Notes))];
        return missing.Length is 0 or > MostMissing
            ? why
            : words.Say("analysis.recordingHintsWords.doNotSoundHere", ("why", why), ("missing", words.Joined(missing)), ("missingCount", missing.Length));
    }

    private static string LongerIn(Words words) => words.Say("analysis.recordingHintsWords.takeALongerSegment");

    private static string TonicOf(MusicalKey key, Words words) => key.Spell(60 + key.TonicPitchClass, words);

    private string Name(int key, Words words) => Spelling.Spell(60 + (key % 12), words);
}