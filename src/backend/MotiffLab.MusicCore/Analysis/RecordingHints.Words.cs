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
            ? words.T("less than an octave", "меньше октавы")
            : words.T(octaves == 1 ? "about an octave" : $"about {octaves} octaves", octaves == 1 ? "около октавы" : $"около {octaves} октав");
        string why = words.T("Around the lowest and the highest sound, with some room to spare.", "Вокруг самого низкого и самого высокого звука, с небольшим запасом.");
        string echo = region.Doubtful is { } key
            ? words.T($" One {Name(key, words)} lies far from the rest and may be an echo.", $" Один звук {Name(key, words)} стоит далеко от остальных, возможно, это призвук.")
            : "";
        return new HintWords(words.T($"Probably between {Name(region.Low, words)} and {Name(region.High, words)}, {size}", $"Похоже, между {Name(region.Low, words)} и {Name(region.High, words)}, {size}"), why + echo);
    }

    /// <summary>«Похоже, E»; of several struck at once the lowest and the highest.</summary>
    public HintWords? FirstIn(Words words) => First switch
    {
        [] => null,
        [var only] => new HintWords(
            words.T($"Probably {Name(only, words)}", $"Похоже, {Name(only, words)}"),
            words.T("The segment starts with one sound.", "Участок начинается с одного звука.")),
        [var low, .., var high] => new HintWords(
            words.T($"Probably {Name(low, words)} at the bottom, {Name(high, words)} on top", $"Похоже, внизу {Name(low, words)}, наверху {Name(high, words)}"),
            words.T("The segment starts with several sounds at once.", "Участок начинается с нескольких звуков сразу.")),
    };

    /// <summary>«Звучат 7 клавиш из 12. Похоже на ля минор», or both homes where the ear cannot tell.</summary>
    public HintWords? HomeIn(Words words)
    {
        if (Home is not { } home)
        {
            return null;
        }

        int count = home.Classes.Count;
        string sound = words.T(
            count == 1 ? "1 key of 12 sounds." : $"{count} keys of 12 sound.",
            $"{(count == 1 ? "Звучит" : "Звучат")} {count} {Words.RussianForm(count, "клавиша", "клавиши", "клавиш")} из 12.");
        return home switch
        {
            { Own: true, Keys: [var key, ..] } => new HintWords($"{sound} {words.T($"Home is {TonicOf(key, words)}", $"Дом {TonicOf(key, words)}")}", words.T("You named it so.", "Так его назвали вы.")),
            { Keys: [] } => new HintWords($"{sound} {words.T("The home is unclear", "Дом неясен")}", LongerIn(words)),
            { Rivals: [var one, var other] } => new HintWords(
                $"{sound} {words.T($"The home is unclear: {TonicOf(one, words)} or {TonicOf(other, words)}", $"Дом неясен: {TonicOf(one, words)} или {TonicOf(other, words)}")}",
                $"{(Bass.Count == 0 ? words.T("There is no bass here. ", "Баса здесь нет. ") : "")}{words.T("Take a longer segment or name the home yourself.", "Возьмите участок длиннее или назовите дом сами.")}"),
            { Keys: [var key, _] } => new HintWords(
                $"{sound} {words.T($"Probably home is {TonicOf(key, words)}, major or minor is unclear", $"Похоже, дом {TonicOf(key, words)}, мажор или минор неясно")}",
                WhyIn(home, key, words)),
            _ => new HintWords($"{sound} {words.T($"Probably {home.Keys[0].NameIn(words)}", $"Похоже на {home.Keys[0].NameIn(words)}")}", WhyIn(home, home.Keys[0], words)),
        };
    }

    /// <summary>«Похоже, в басу по очереди A, E, A», or that the musician named what is there.</summary>
    public HintWords? BassIn(Words words)
    {
        if (Basses is not { } basses)
        {
            return null;
        }

        string named = basses.Named ? words.T("What you named yourself stays yours.", "Что подписали вы, остаётся вашим.") : "";
        if (basses.Places.Count == 0)
        {
            return new HintWords(words.T("You named the chords here yourself", "Аккорды здесь подписали вы сами"), named);
        }

        // Two alike come one after another only about a place the musician named, and are told once.
        string[] names = [.. basses.Places.Where((place, index) => index == 0 || basses.Places[index - 1].Key % 12 != place.Key % 12).Select(place => Name(place.Key, words))];
        string touch = words.T("A touch of a bass over the wave opens its chord.", "Аккорд открывается касанием баса над волной.");
        return new HintWords(
            names is [var only]
                ? basses.Named ? words.T($"Probably {only} in the bass", $"Похоже, в басу {only}")
                : words.T($"Probably {only} in the bass all along", $"Похоже, в басу всё время {only}")
                : words.T($"Probably in the bass in turn: {words.Listed(names, MostBasses, ", ", " ")}", $"Похоже, в басу по очереди {words.Listed(names, MostBasses, ", ", " ")}"),
            named.Length == 0 ? touch : $"{touch} {named}");
    }

    /// <summary>«Похоже на аккорд E: E, G♯, B.», or that only the bass is heard.</summary>
    public string ChordIn(HintBass bass, Words words)
    {
        if (bass.Chord is not { } chord)
        {
            return words.T($"The chord over {Name(bass.Key, words)} is unclear, only the bass is heard.", $"Аккорд над {Name(bass.Key, words)} неясен, слышен только бас.");
        }

        string tones = string.Join(", ", chord.SpelledIn(Spelling).Select(tone => tone.Name(words.Notes)));
        return words.T($"Probably the chord {chord.Symbol(Spelling)}: {tones}.", $"Похоже на аккорд {chord.Symbol(Spelling)}: {tones}.");
    }

    /// <summary>What a key stands on: the bass that comes to its home, a minor's raised seventh, the notes of its scale that do not sound.</summary>
    private static string WhyIn(HintHome home, MusicalKey key, Words words)
    {
        var parts = new List<string>();
        if (home.Homes > 0)
        {
            parts.Add(home.Homes > 1
                ? words.T($"the bass comes back to {TonicOf(key, words)}", $"бас возвращается на {TonicOf(key, words)}")
                : words.T($"the bass touches {TonicOf(key, words)}", $"в басу есть {TonicOf(key, words)}"));
        }

        int leading = (key.TonicPitchClass + 11) % 12;
        if (key.Mode == KeyMode.Minor && home.Classes.Contains(leading))
        {
            string name = key.Spell(60 + leading, words);
            parts.Add(words.T($"{name} sounds beside it", $"рядом звучит {name}"));
        }

        string why = parts.Count > 0 ? $"{Words.Capitalize(string.Join(", ", parts))}." : words.T("The keys heard fit it best together.", "Услышанные клавиши вместе ближе всего к нему.");
        string[] missing = [.. KeyReference.ScaleOf(key, key.Mode == KeyMode.Major ? ScaleForm.Major : ScaleForm.NaturalMinor)
            .Where(tone => !home.Classes.Contains(tone.PitchClass)).Select(tone => tone.Name(words.Notes))];
        return missing.Length is 0 or > MostMissing
            ? why
            : $"{why} {words.T($"{words.Joined(missing)} {(missing.Length == 1 ? "does" : "do")} not sound here.", $"{words.Joined(missing)} на участке нет.")}";
    }

    private static string LongerIn(Words words) => words.T("Take a longer segment.", "Возьмите участок длиннее.");

    private static string TonicOf(MusicalKey key, Words words) => key.Spell(60 + key.TonicPitchClass, words);

    private string Name(int key, Words words) => Spelling.Spell(60 + (key % 12), words);
}