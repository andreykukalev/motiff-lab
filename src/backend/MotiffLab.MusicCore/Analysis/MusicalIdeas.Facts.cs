
namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The ideas' names, titles and lines (why each was chosen), written from what <c>MusicalIdeas.cs</c>
/// measured (<see cref="ThemeFound"/>, <see cref="ContrastFound"/>, <see cref="SequenceFound"/>, the peak's bar and
/// height). No notes, meter or search belong here.
/// </summary>
internal static partial class MusicalIdeas
{
    /// <summary>Notes per beat this many times the theme's, or fewer by as much, are said to be denser or sparser.</summary>
    private const double DensityRatio = 1.5;

    /// <summary>"Theme · bars 1–8"; "Тема · такты 1–8".</summary>
    private static string Title(string name, int firstBar, int lastBar, Words w) => $"{name} · {w.Bars(firstBar, lastBar)}";

    private static string MotifTitle(int firstBar, int lastBar, Words w) => Title(MotifName(w), firstBar, lastBar, w);

    private static string MotifName(Words w) => w.Say("analysis.musicalIdeas.motif");

    private static (string Name, string Why) ThemeText(ThemeFound found, Words w)
    {
        string why = found.Period
            ? w.Say("analysis.musicalIdeas.theFirstTwoPhrasesBegin")
            : w.Say("analysis.musicalIdeas.thePiecesFirstPhrase", ("value", found.FirstClose switch
            {
                CloseKind.Full => w.Say("analysis.musicalIdeas.endingOnAFullClose"),
                CloseKind.Half => w.Say("analysis.musicalIdeas.endingOnAHalfClose"),
                _ => ".",
            }));
        if (found.Returns > 0)
        {
            why += " " + Returns(found, w);
        }

        return (w.Say("analysis.musicalIdeas.theme"), why);
    }

    /// <summary>"Its opening comes back 9 times, 2 of them at another pitch, and opens A twice and B once."</summary>
    private static string Returns(ThemeFound found, Words w)
    {
        string text = w.Say("analysis.musicalIdeas.itsOpeningComesBackTimes", ("returns", found.Returns));
        if (found.Moved > 0)
        {
            text += w.Say("analysis.musicalIdeas.ofThemAtAnotherPitch", ("moved", found.Moved));
        }

        if (found.Opens.Count > 0)
        {
            text += w.Say("analysis.musicalIdeas.andOpens", ("tallied", w.Joined(w.Tallied(found.Opens))));
        }

        return text + ".";
    }

    private static (string Name, string Why) ContrastText(ContrastFound found, Words w)
    {
        List<string> differences = [.. new[] { DensityAgainst(found, w), RegisterAgainst(found, w), KeyAgainst(found, w) }.OfType<string>()];
        string why = w.Say(
            "analysis.musicalIdeas.sectionBeginsHereWithMaterial", ("label", found.Label), ("openingLabel", found.OpeningLabel),
            ("differencesCountUp", differences.Count > 0), ("differences", differences.Count > 0 ? w.Joined(differences) : ""));
        return (w.Say("analysis.musicalIdeas.contrast", ("label", found.Label)), why);
    }

    /// <summary>"denser (2.3 notes a beat against 1.1)", "sparser (…)", or null when the two are close.</summary>
    private static string? DensityAgainst(ContrastFound found, Words w)
    {
        double density = found.Density;
        double against = found.Against;
        string numbers = w.Say("analysis.musicalIdeas.notesABeatAgainst", ("density", w.Decimal((decimal)density)), ("against", w.Decimal((decimal)against)));
        return against > 0 && density >= against * DensityRatio ? w.Say("analysis.musicalIdeas.denser", ("numbers", numbers))
            : density > 0 && density * DensityRatio <= against ? w.Say("analysis.musicalIdeas.sparser", ("numbers", numbers))
            : null;
    }

    /// <summary>"reaching an octave higher", "staying 7 semitones lower", by the highest notes, or null when they are close.</summary>
    private static string? RegisterAgainst(ContrastFound found, Words w)
    {
        int high = found.Higher;
        return high >= RegisterStep ? w.Say("analysis.musicalIdeas.reachingHigher", ("interval", Interval(high, w)))
            : high <= -RegisterStep ? w.Say("analysis.musicalIdeas.stayingLower", ("interval", Interval(-high, w)))
            : null;
    }

    /// <summary>"in C major", with "(inferred)" when the key lane infers it, or null in the theme's key.</summary>
    private static string? KeyAgainst(ContrastFound found, Words w) =>
        found.Key is { } key
            ? w.Say("analysis.musicalIdeas.inInferred", ("key", key.Key.NameIn(w)), ("inferred", key.Inferred))
            : null;

    private static (string Name, string Why) SequenceText(SequenceFound found, Words w)
    {
        int[] steps = found.Steps;
        string by = Interval(Math.Abs(steps[0]), w);
        string how = steps.Distinct().Count() == 1
            ? steps[0] > 0 ? w.Say("analysis.musicalIdeas.eachTimeHigherBy", ("by", by)) : w.Say("analysis.musicalIdeas.eachTimeLowerBy", ("by", by))
            : steps.All(step => step > 0) ? w.Say("analysis.musicalIdeas.eachTimeHigher")
            : steps.All(step => step < 0) ? w.Say("analysis.musicalIdeas.eachTimeLower")
            : w.Say("analysis.musicalIdeas.eachTimeAtAnotherPitch");
        string why = w.Say("analysis.musicalIdeas.oneBarHeardTimesIn", ("statements", found.Statements), ("how", how));
        return (w.Say("analysis.musicalIdeas.sequence"), why);
    }

    /// <summary>The peak's line: its <paramref name="bar"/> and how far its note lies <paramref name="above"/> the theme's highest, in semitones.</summary>
    private static (string Name, string Why) PeakText(int bar, int above, Words w)
    {
        string why = w.Say("analysis.musicalIdeas.holdsTheHighestNoteOf", ("bar", bar), ("interval", Interval(above, w)));
        return (w.Say("analysis.musicalIdeas.highestPoint"), why);
    }

    /// <summary>"an octave", "2 octaves", "7 semitones"; "октаву", "2 октавы", "7 полутонов".</summary>
    private static string Interval(int semitones, Words w) => semitones switch
    {
        12 => w.Say("analysis.musicalIdeas.anOctave"),
        _ when semitones % 12 == 0 => w.Say("analysis.musicalIdeas.octaves", ("semitones", semitones / 12)),
        _ => w.Say("analysis.musicalIdeas.semitones", ("semitones", semitones)),
    };
}