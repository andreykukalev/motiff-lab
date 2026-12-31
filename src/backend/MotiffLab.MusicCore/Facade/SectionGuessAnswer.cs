using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The app's version of the piece's sections in words, with its grounds, or beside the musician's own only where it parts from them (canvas VP-10 to VP-12).</summary>
internal static class SectionGuessAnswer
{
    private const int NumbersInWords = 10;

    /// <summary>
    /// structure.guess: {"headline" («Похоже, пять разделов: A B A C A.»), "grounds": [{"text", "spoken"}], "sections": each its place
    /// (<see cref="OwnReadingAnswer.Place"/>) with "letter", "differences": where it parts from the musician's sections, none without any, each the place of the app's
    /// section with "letter", "at" («39.3»), "was" (the tick theirs starts at) and "wasAt" («40.»), both null where they have none there, "text" and "spoken", the
    /// reason}. "grounds" are told without sections of theirs only; "sections" are empty where the notes ground no version.
    /// </summary>
    public static void Write(Utf8JsonWriter json, SessionPiece state, IReadOnlyList<GuessedSection> sections, int semitones)
    {
        MeterMap meter = state.Piece.Meter;
        IReadOnlyList<OwnSection> own = state.Project.OwnReading.Sections;
        IReadOnlyList<SectionDifference> differences = own.Count == 0 ? [] : SectionDifference.Of(sections, own, meter);
        BarText shown = BarText.OnScreen(state.Words, meter), spoken = BarText.Spoken(state.Words);
        json.WriteString("headline", Headline(sections, differences, own.Count, state.Words));
        OwnReadingAnswer.List(json, "grounds", own.Count > 0 || sections.Count == 0 ? [] : Grounds(sections, state, semitones), ground =>
        {
            json.WriteString("text", ground(shown));
            json.WriteString("spoken", ground(spoken));
        });
        OwnReadingAnswer.List(json, "sections", sections, section =>
        {
            OwnReadingAnswer.Place(json, section.Span, state);
            json.WriteString("letter", section.Letter);
        });
        OwnReadingAnswer.List(json, "differences", differences, difference =>
        {
            OwnReadingAnswer.Place(json, difference.Guess.Span, state);
            json.WriteString("letter", difference.Guess.Letter);
            json.WriteString("at", At(difference.Guess.Span.Onset, state, shown));
            Answer.OptionalNumber(json, "was", difference.Own?.Span.Onset.Value);
            json.WriteString("wasAt", difference.Own is { } theirs ? At(theirs.Span.Onset, state, shown) : null);
            json.WriteString("text", Reason(difference.Guess, state, semitones, shown));
            json.WriteString("spoken", Reason(difference.Guess, state, semitones, spoken));
        });
    }

    /// <summary>«39.3», «84.»; «такта 39, доли 3»: where something starts.</summary>
    private static string At(Tick at, SessionPiece state, BarText text) => text.Since(BarSpan.Of(state.Piece.Meter, state.Piece.End, TickSpan.FromBounds(at, state.Piece.End)));

    private static string Headline(IReadOnlyList<GuessedSection> sections, IReadOnlyList<SectionDifference> differences, int own, Words words)
    {
        string count = InWords(sections.Count, words, feminine: false);
        string counted = words.T($"{count} sections", $"{count} {Words.RussianForm(sections.Count, "раздел", "раздела", "разделов")}");
        if (own != sections.Count || differences.Any(static difference => difference.Own is null))
        {
            return words.T($"It seems {counted}: ", $"Похоже, {counted}: ") + $"{string.Join(' ', sections.Select(static section => section.Letter))}.";
        }

        if (differences.Count == 0)
        {
            return words.T($"It seems the same {counted}, with the same edges.", $"Похоже, те же {counted}, и границы те же.");
        }

        string edges = InWords(differences.Count, words, feminine: true);
        bool earlier = differences.All(static difference => difference.Guess.Span.Onset < difference.Own!.Span.Onset), later = differences.All(static difference => difference.Guess.Span.Onset > difference.Own!.Span.Onset);
        string where = earlier ? words.T("earlier than yours", "раньше ваших") : later ? words.T("later than yours", "позже ваших") : words.T("elsewhere than yours", "не там, где ваши");
        return words.T(
            $"It seems the same {counted}, but {edges} {(differences.Count == 1 ? "edge" : "edges")} {where}.",
            $"Похоже, те же {counted}, но {edges} {Words.RussianForm(differences.Count, "граница", "границы", "границ")} {where}.");
    }

    /// <summary>What the version stands on: the returns of the beginning, what is heard once, and a section that starts on a repeated bass note.</summary>
    private static IEnumerable<Func<BarText, string>> Grounds(IReadOnlyList<GuessedSection> sections, SessionPiece state, int semitones)
    {
        Words words = state.Words;
        GuessedSection[] returns = [.. sections.Skip(1).Where(static section => section.IsOpening)];
        yield return text => words.T(
            $"The first notes of the piece come back {words.Joined([.. returns.Select(section => $"from {At(section.Span.Onset, state, text)}")])}, at the same pitch.",
            $"{Words.Capitalize(words.Joined([.. returns.Select(section => $"с {At(section.Span.Onset, state, text)}")]))} возвращаются первые ноты пьесы, на той же высоте.");
        string[] once = [.. sections.Where(static section => !section.IsOpening).Select(static section => section.Letter)];
        yield return _ => words.T(
            $"{words.Joined(once)} {(once.Length == 1 ? "is" : "are")} heard only once.",
            $"{words.Joined(once)} {(once.Length == 1 ? "звучит" : "звучат")} только один раз.");
        foreach (GuessedSection section in sections.Where(static section => section.Bass is not null))
        {
            yield return _ => words.T(
                $"Section {section.Letter} starts where the bass repeats the note {Note(section, state, semitones)}.",
                $"Раздел {section.Letter} начинается там, где бас повторяет ноту {Note(section, state, semitones)}.");
        }
    }

    /// <summary>Why the app starts a section where it does.</summary>
    private static string Reason(GuessedSection section, SessionPiece state, int semitones, BarText text)
    {
        Words words = state.Words;
        Bar start = section.Start, first = state.Piece.Meter.GetBar(1);
        string bar = text.Bars([start.Number], 1);
        return section switch
        {
            _ when section.Span.Onset == Tick.Zero => words.T("The piece starts here.", "Здесь начинается пьеса."),
            { IsOpening: true, Pickup: > 0 } => BarText.Ended(words.T(
                $"The return starts with the last {(section.Pickup == 1 ? "note" : $"{InWords(section.Pickup, words, feminine: false)} notes")} of {text.Bars([start.Number - 1], 1)}",
                $"Возврат начинается с {LastNotes(section.Pickup)} {(text.Numerals ? text.Bars([start.Number - 1], 1) : words.BarsGenitive(start.Number - 1, start.Number - 1))}")),
            { IsOpening: true } when Same(start, first, state) => words.T($"{Words.Capitalize(bar)} is {text.Bars([first.Number], 1)} note for note.", $"{Words.Capitalize(bar)} совпадает с {(text.Numerals ? text.Bars([first.Number], 1) : $"тактом {first.Number}")} нота в ноту."),
            { IsOpening: true } => BarText.Ended(words.T($"The melody of the beginning is heard again {text.In([start.Number], 1)}", $"{Words.Capitalize(text.In([start.Number], 1))} снова звучит мелодия начала")),
            { Bass: not null } => words.T(
                $"{Words.Capitalize(text.In([start.Number], 1))} the bass already repeats the note {Note(section, state, semitones)}.",
                $"{Words.Capitalize(text.In([start.Number], 1))} бас уже повторяет ноту {Note(section, state, semitones)}."),
            _ => words.T(
                $"What starts {text.In([start.Number], 1)} is heard nowhere outside this section.",
                $"То, что начинается {text.In([start.Number], 1)}, вне этого раздела нигде не звучит."),
        };
    }

    /// <summary>«двух последних нот»: how many of them, after «с».</summary>
    private static string LastNotes(int count)
    {
        string[] said = ["", "двух", "трёх", "четырёх", "пяти", "шести", "семи", "восьми", "девяти", "десяти"];
        return count == 1 ? "последней ноты" : $"{(count <= said.Length ? said[count - 1] : $"{count}")} последних нот";
    }

    /// <summary>Whether the two bars hold the same notes at the same places, in both hands.</summary>
    private static bool Same(Bar bar, Bar other, SessionPiece state)
    {
        return Of(bar).SetEquals(Of(other));

        HashSet<(long, Pitch)> Of(Bar of) => [.. state.Notes.Where(note => of.Span.Contains(note.Span.Onset)).Select(note => (note.Span.Onset.Value - of.Span.Onset.Value, note.Pitch))];
    }

    /// <summary>The bass note a section starts on, as the key shown writes it.</summary>
    private static string Note(GuessedSection section, SessionPiece state, int semitones) =>
        new MusicalKey(Transposition.Moved(state.Project.OwnReading.SignatureAt(section.Span.Onset, state.Piece.Keys)?.Fifths ?? 0, semitones), KeyMode.Major)
            .Spell(section.Bass!.Value.MidiNumber + semitones, state.Words);

    /// <summary>«пять», «три»: a small count in words, in the nominative; <paramref name="feminine"/> as «граница» asks for.</summary>
    private static string InWords(int count, Words words, bool feminine)
    {
        string[] said = words.IsRussian
            ? [feminine ? "одна" : "один", feminine ? "две" : "два", "три", "четыре", "пять", "шесть", "семь", "восемь", "девять", "десять"]
            : ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"];
        return count is > 0 and <= NumbersInWords ? said[count - 1] : $"{count}";
    }
}