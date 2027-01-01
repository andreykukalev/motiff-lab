using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The app's version of the piece's sections in words, with its grounds, or beside the musician's own only where it parts from them (canvas VP-10 to VP-12).</summary>
internal static class SectionGuessAnswer
{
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
        string counted = words.Say("facade.sectionGuess.sections", ("count", count), ("sectionsCount", sections.Count));
        if (own != sections.Count || differences.Any(static difference => difference.Own is null))
        {
            return words.Say("facade.sectionGuess.itSeems", ("counted", counted), ("sections", string.Join(' ', sections.Select(static section => section.Letter))));
        }

        if (differences.Count == 0)
        {
            return words.Say("facade.sectionGuess.itSeemsTheSameWith", ("counted", counted));
        }

        string edges = InWords(differences.Count, words, feminine: true);
        bool earlier = differences.All(static difference => difference.Guess.Span.Onset < difference.Own!.Span.Onset), later = differences.All(static difference => difference.Guess.Span.Onset > difference.Own!.Span.Onset);
        string where = earlier ? words.Say("facade.sectionGuess.earlierThanYours") : later ? words.Say("facade.sectionGuess.laterThanYours") : words.Say("facade.sectionGuess.elsewhereThanYours");
        return words.Say("facade.sectionGuess.itSeemsTheSameBut", ("counted", counted), ("edges", edges), ("differencesCount", differences.Count), ("where", where));
    }

    /// <summary>What the version stands on: the returns of the beginning, what is heard once, and a section that starts on a repeated bass note.</summary>
    private static IEnumerable<Func<BarText, string>> Grounds(IReadOnlyList<GuessedSection> sections, SessionPiece state, int semitones)
    {
        Words words = state.Words;
        GuessedSection[] returns = [.. sections.Skip(1).Where(static section => section.IsOpening)];
        yield return text =>
        {
            string from = words.Joined([.. returns.Select(section => words.Say("facade.sectionGuess.from", ("at", At(section.Span.Onset, state, text))))]);
            return words.Say("facade.sectionGuess.comesBack", ("from", from), ("start", Words.Capitalize(from)));
        };
        string[] once = [.. sections.Where(static section => !section.IsOpening).Select(static section => section.Letter)];
        yield return _ => words.Say("facade.sectionGuess.areHeardOnlyOnce", ("once", words.Joined(once)), ("onceCount", once.Length));
        foreach (GuessedSection section in sections.Where(static section => section.Bass is not null))
        {
            yield return _ => words.Say("facade.sectionGuess.sectionStartsWhereTheBass", ("letter", section.Letter), ("note", Note(section, state, semitones)));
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
            _ when section.Span.Onset == Tick.Zero => words.Say("facade.sectionGuess.thePieceStartsHere"),
            { IsOpening: true, Pickup: > 0 } => BarText.Ended(words.Say(
                "facade.sectionGuess.startsWithLastNotes", ("count", section.Pickup),
                ("bar", text.Numerals ? text.Bars([start.Number - 1], 1) : words.BarsGenitive(start.Number - 1, start.Number - 1)))),
            { IsOpening: true } when Same(start, first, state) => words.Say(
                "facade.sectionGuess.noteForNote", ("bar", Words.Capitalize(bar)),
                ("first", text.Numerals ? text.Bars([first.Number], 1) : words.Say("facade.sectionGuess.bar", ("number", first.Number)))),
            { IsOpening: true } => BarText.Ended(words.Say(
                "facade.sectionGuess.theMelodyOfTheBeginning", ("in", text.In([start.Number], 1)), ("in2", Words.Capitalize(text.In([start.Number], 1))))),
            { Bass: not null } => words.Say("facade.sectionGuess.theBassAlreadyRepeatsThe", ("in", Words.Capitalize(text.In([start.Number], 1))), ("note", Note(section, state, semitones))),
            _ => words.Say("facade.sectionGuess.whatStartsIsHeardNowhere", ("in", text.In([start.Number], 1))),
        };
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
    private static string InWords(int count, Words words, bool feminine) => words.Say("facade.sectionGuess.count", ("count", count), ("feminine", feminine));
}