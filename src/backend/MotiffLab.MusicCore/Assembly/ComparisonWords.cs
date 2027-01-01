using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assembly;

/// <summary>
/// What a comparison of two places says (canvas F-07, F-19…F-24): the line over the notes, and between the rows what became
/// what, as short as it can be. Never why. Each note is named as <paramref name="spelled"/> writes it in its row, the first or not.
/// </summary>
internal sealed class ComparisonWords(PlaceComparison comparison, Words words, Func<Note, bool, SpelledPitch> spelled)
{
    /// <summary>How many bars that differ the line names; the rest are counted.</summary>
    private const int MostNamed = 3;

    /// <summary>How many notes a side names before «…».</summary>
    private const int MostNotes = 6;

    /// <summary>Up to so many notes that only changed their pitch are said one a line.</summary>
    private const int MostApart = 2;

    /// <summary>«Отличается только конец: 8. и 23.», «То же на кварту выше», «Общего мало, отличия не отмечены»: the line over the notes, the bars as <paramref name="text"/> writes them.</summary>
    /// <param name="phrases">Whether both places are the musician's phrases.</param>
    public string Line(BarText text, bool phrases) => comparison.Are switch
    {
        PlacesAre.LittleInCommon => words.Say("assembly.comparisonWords.littleInCommonTheDifferences"),
        PlacesAre.OtherMeter => words.Say("assembly.comparisonWords.differentMetersTheDifferencesAre"),
        PlacesAre.Same when comparison.Semitones == 0 => phrases ? words.Say("assembly.comparisonWords.thePhrasesAreTheSame") : words.Say("assembly.comparisonWords.thePlacesAreTheSame"),
        PlacesAre.Same => Moved(),
        _ when comparison.Semitones == 0 => Words.Capitalize(Differ(text)),
        _ => $"{Moved()}, {Differ(text)}",
    };

    private string Moved() => Moved(comparison.Semitones, words);

    /// <summary>«То же на кварту выше»: a place that is another one moved by <paramref name="semitones"/>.</summary>
    public static string Moved(int semitones, Words words)
    {
        string by = AssemblyWords.Size(semitones, words);
        return semitones > 0 ? words.Say("assembly.comparisonWords.theSameHigher", ("by", by)) : words.Say("assembly.comparisonWords.theSameLower", ("by", by));
    }

    private string Differ(BarText text)
    {
        IReadOnlyList<PlaceDifference> all = comparison.Differences;
        bool toTheEnd = all[^1].To == comparison.Bars.Count - 1 && Beside(all[^1]);
        if (all.Count == 1 && toTheEnd && all[0].From > 0)
        {
            return words.Say("assembly.comparisonWords.onlyTheEndDiffers", ("pair", Pair(all[0], text)));
        }

        bool alone = all.Any(each => !Beside(each));
        string[] named = [.. all.Select((each, index) => alone && toTheEnd && index == all.Count - 1 ? words.Say("assembly.comparisonWords.theEnd", ("pair", Pair(each, text))) : Pair(each, text))];
        string listed = named.Length > MostNamed
            ? words.Say("assembly.comparisonWords.andMore", ("named", string.Join(", ", named.Take(MostNamed))), ("namedCount", named.Length - MostNamed))
            : alone && named.Length > 1 ? words.Say("assembly.comparisonWords.lastOfAList", ("named", string.Join(", ", named[..^1])), ("value", Beside(all[^2]) ? "" : ","), ("last", named[^1]))
            : string.Join(", ", named);
        return words.Say("assembly.comparisonWords.differ", ("one", all.Count == 1 && all[0].From == all[0].To), ("places", listed));
    }

    private bool Beside(PlaceDifference difference) => comparison.Bars[difference.From] is { First: not null, Second: not null };

    /// <summary>«8. и 23.»; «8., которого во второй нет».</summary>
    private string Pair(PlaceDifference difference, BarText text)
    {
        ComparedBar from = comparison.Bars[difference.From], to = comparison.Bars[difference.To];
        if (from is { First: { } first, Second: { } second })
        {
            return words.Say("assembly.comparisonWords.twoBars", ("bars", text.Bars([first.Number], 1)), ("bars2", text.Bars([second.Number], 1)));
        }

        bool one = difference.From == difference.To;
        return words.Say("assembly.comparisonWords.whichTheFirstHasNot", ("lone", Lone(from, to, text)), ("isFirst", from.First is null), ("one", one));
    }

    /// <summary>«8.», «8–9», «затакт»: bars only one of the places has.</summary>
    private string Lone(ComparedBar from, ComparedBar to, BarText text)
    {
        PlaceBar first = (from.First ?? from.Second)!.Value, last = (to.First ?? to.Second)!.Value;
        return first.Upbeat ? words.Say("assembly.comparisonWords.theUpbeat") : text.Bars([.. Enumerable.Range(first.Number, last.Number - first.Number + 1)], 1);
    }

    /// <summary>«E → D», «A держится → A, B, C, D», «левая: A октавой», «8. есть только в первой»: what stands between the rows, a line each.</summary>
    public IReadOnlyList<string> Between(PlaceDifference difference, BarText text)
    {
        if (!Beside(difference))
        {
            ComparedBar from = comparison.Bars[difference.From];
            return [$"{Lone(from, comparison.Bars[difference.To], text)} {OnlyIn(first: from.First is not null)}"];
        }

        Note[] all = [.. difference.First, .. difference.Second];
        if (all.All(static note => note.Hand is null))
        {
            return Hand(text, difference, difference.First, difference.Second);
        }

        ILookup<Hand, Note> first = difference.First.ToLookup(StaffHands.OnTwoStaves), second = difference.Second.ToLookup(StaffHands.OnTwoStaves);
        string left = words.Say("assembly.comparisonWords.left");
        return [.. Hand(text, difference, [.. first[Events.Hand.Right]], [.. second[Events.Hand.Right]]), .. Hand(text, difference, [.. first[Events.Hand.Left]], [.. second[Events.Hand.Left]]).Select(line => left + line)];
    }

    private string OnlyIn(bool first) => first ? words.Say("assembly.comparisonWords.onlyInTheFirst") : words.Say("assembly.comparisonWords.onlyInTheSecond");

    private string[] Hand(BarText text, PlaceDifference difference, IReadOnlyList<Note> first, IReadOnlyList<Note> second)
    {
        if (first.Count + second.Count == 0)
        {
            return [];
        }

        if (first.Count == 0 || second.Count == 0)
        {
            return [Alone(text, difference, first.Count == 0 ? second : first, first.Count > 0)];
        }

        (Note First, Note Second)[] pairs = first.Count == second.Count ? [.. first.Zip(second)] : [];
        if (pairs.Length > 0 && pairs.All(pair => At(difference, pair.First, true) == At(difference, pair.Second, false)))
        {
            if (pairs.All(static pair => pair.First.Pitch == pair.Second.Pitch))
            {
                return Lengths(text, pairs);
            }

            if (pairs.Length <= MostApart && pairs.All(static pair => pair.First.Span.Duration == pair.Second.Span.Duration))
            {
                return [.. pairs.Select(pair => Became(text, [pair.First], [pair.Second]))];
            }
        }

        return [Held(difference, first, second) ? words.Say("assembly.comparisonWords.held", ("names", Names(first, true)), ("then", Then(text)), ("names2", Names(second, false))) : Became(text, first, second)];
    }

    /// <summary>One long note of the first place is the first of several in the second.</summary>
    private bool Held(PlaceDifference difference, IReadOnlyList<Note> first, IReadOnlyList<Note> second) =>
        first is [var one] && second.Count > 1 && second[0].Pitch == one.Pitch && one.Span.Duration > second[0].Span.Duration && At(difference, one, true) == At(difference, second[0], false);

    /// <summary>What stands between a note in the first row and what it is in the second: an arrow, and in words for a screen reader.</summary>
    private string Then(BarText text) => text.Numerals ? " → " : words.Say("assembly.comparisonWords.inTheSecond");

    /// <summary>«E → D»; the same letters in another octave say so.</summary>
    private string Became(BarText text, IReadOnlyList<Note> first, IReadOnlyList<Note> second)
    {
        (string before, string after) = (Names(first, true), Names(second, false));
        int[] moved = first.Count == second.Count ? [.. first.Zip(second, static (one, other) => other.Pitch.MidiNumber - one.Pitch.MidiNumber).Distinct()] : [];
        string octave = moved is [12] ? words.Say("assembly.comparisonWords.anOctaveHigher") : moved is [-12] ? words.Say("assembly.comparisonWords.anOctaveLower") : before == after ? words.Say("assembly.comparisonWords.inAnotherOctave") : "";
        return $"{before}{Then(text)}{after}{(before == after ? octave : "")}";
    }

    /// <summary>«восьмая → четверть»: notes that are only as long as others.</summary>
    private string[] Lengths(BarText text, (Note First, Note Second)[] pairs)
    {
        (string Before, string After)[] changed = [.. pairs.Select(pair => (MotifAnalyzer.ValueName(pair.First.Span.Duration, words), MotifAnalyzer.ValueName(pair.Second.Span.Duration, words))).Distinct()];
        return changed is [var (before, after)] && before != after
            ? [$"{before}{Then(text)}{after}"]
            : [words.Say("assembly.comparisonWords.otherLengths", ("names", Names([.. pairs.Select(static pair => pair.First)], true)))];
    }

    /// <summary>Notes only one place has: «A октавой» where all of them double what sounds in both, else «A есть только во второй».</summary>
    private string Alone(BarText text, PlaceDifference difference, IReadOnlyList<Note> notes, bool first)
    {
        PlaceBar bar = (first ? comparison.Bars[difference.From].First : comparison.Bars[difference.From].Second)!.Value;
        bool doubled = notes.All(note => Doubled(note, bar));
        string octave = words.Say("assembly.comparisonWords.inOctaves");
        string names = Names(notes, first);
        return !doubled ? $"{names} {OnlyIn(first)}" : first ? $"{names} {octave}{Then(text)}{names}" : $"{names} {octave}";
    }

    /// <summary>The notes that the piece has beside those that differ, to find what they double.</summary>
    public required ILookup<Tick, Note> Together { get; init; }

    private bool Doubled(Note note, PlaceBar bar) => bar.Span.Contains(note.Span.Onset)
        && Together[note.Span.Onset].Any(other => other.Id != note.Id && (other.Pitch.MidiNumber - Written(note)) is 12 or -12);

    /// <summary>The note's pitch in the piece, where it is named moved to the other key.</summary>
    private int Written(Note note) => Together[note.Span.Onset].First(other => other.Id == note.Id).Pitch.MidiNumber;

    private long At(PlaceDifference difference, Note note, bool first)
    {
        PlaceBar bar = (first ? comparison.Bars[difference.From].First : comparison.Bars[difference.From].Second)!.Value;
        return note.Span.Onset.Value - bar.Span.Onset.Value + bar.At;
    }

    /// <summary>«A, B, C, D», a letter for each note, a long list cut.</summary>
    private string Names(IReadOnlyList<Note> notes, bool first)
    {
        string[] names = [.. notes.Select(note => NoteNames.Name(spelled(note, first), words.Notes, octave: false))];
        return names.Length > MostNotes ? string.Join(", ", names.Take(MostNotes)) + "…" : string.Join(", ", names);
    }
}