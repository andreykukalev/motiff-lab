using System.Xml.Linq;

using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The lines of «Как читать эти знаки» (v1.16 plan item 3): one short line a sign, its name, a colon and how to play it, in English
/// and Russian, for the signs <see cref="MeiWriter"/> draws; <see cref="DrawnSigns"/> picks the ones drawn. Templates only,
/// no AI; only words, no reading of the notes.
/// </summary>
internal static class SignCatalogue
{
    /// <summary>The steps the sharps of a key signature are on, in their order (0 for C); the flats go the other way.</summary>
    private static readonly int[] s_sharps = [3, 0, 4, 1, 5, 2, 6];

    /// <summary>"at the start of each line"; «в начале каждой строки»: where the page repeats a clef or a key signature.</summary>
    public static string EveryLine(Words w) => w.Say("notation.signCatalogue.atTheStartOfEach");

    /// <summary>"Time signature 3/8: 3 eighths a bar, count to 3"; «Размер 3/8: в такте 3 восьмых, считайте до 3».</summary>
    public static string Meter(int count, int unit, Words w)
    {
        string beats = unit switch
        {
            1 => w.Say("notation.signCatalogue.wholeNotes", ("count", count)),
            2 => w.Say("notation.signCatalogue.halfNotes", ("count", count)),
            4 => w.Say("notation.signCatalogue.quarters", ("count", count)),
            8 => w.Say("notation.signCatalogue.eighths", ("count", count)),
            16 => w.Say("notation.signCatalogue.sixteenths", ("count", count)),
            _ => w.Say("notation.signCatalogue.1Notes", ("count", count), ("unit", unit)),
        };
        return w.Say("notation.signCatalogue.timeSignatureABarCount", ("count", count), ("unit", unit), ("beats", beats));
    }

    /// <summary>The note on a step (0 for C) as the musician names notes: "G"; «соль».</summary>
    private static string Named(int step, Words w) => NoteNames.Name(new SpelledPitch(step, 0, 0), w.Notes, octave: false);

    /// <summary>A clef by its kind: "treble", "bass", "trebleOctave" (a guitar's), "tablature".</summary>
    public static string Clef(string kind, Words w) => kind switch
    {
        "treble" => w.Say("notation.signCatalogue.trebleClefTheNoteOn", ("named", Named(4, w))),
        "bass" => w.Say("notation.signCatalogue.bassClefTheNoteOn", ("named", Named(3, w))),
        "trebleOctave" => w.Say("notation.signCatalogue.trebleClefWithAn8"),
        _ => w.Say("notation.signCatalogue.tablatureTheLinesAreThe"),
    };

    /// <summary>
    /// "2 flats in the key signature (B, E): these notes are a semitone lower throughout unless marked"; a change says it is
    /// new, or that the key signature is cancelled.
    /// </summary>
    public static string Key(int fifths, bool changed, Words w)
    {
        if (fifths == 0)
        {
            return w.Say("notation.signCatalogue.keySignatureCancelledNoSharps");
        }

        int count = Math.Abs(fifths);
        IEnumerable<int> steps = fifths > 0 ? s_sharps.Take(count) : s_sharps.Reverse().Take(count);
        string notes = string.Join(", ", steps.Select(step => Named(step, w)));
        string what = fifths > 0
            ? w.Say("notation.signCatalogue.sharpsTheseNotesAreA", ("count", count), ("notes", notes))
            : w.Say("notation.signCatalogue.flatsTheseNotesAreA", ("count", count), ("notes", notes));
        return changed
            ? w.Say("notation.signCatalogue.newKeySignatureFromHere", ("what", what))
            : w.Say("notation.signCatalogue.keySignatureThroughoutUnlessMarked", ("what", what));
    }

    /// <summary>A written accidental, MEI's "s", "f", "n", "x" or "ff"; null for another.</summary>
    public static (string Kind, string Text)? Accidental(string accid, Words w) => accid switch
    {
        "s" => ("sharp", w.Say("notation.signCatalogue.sharpTheNoteASemitone")),
        "f" => ("flat", w.Say("notation.signCatalogue.flatTheNoteASemitone")),
        "n" => ("natural", w.Say("notation.signCatalogue.naturalCancelsASharpOr")),
        "x" => ("doubleSharp", w.Say("notation.signCatalogue.doubleSharpTheNoteA")),
        "ff" => ("doubleFlat", w.Say("notation.signCatalogue.doubleFlatTheNoteA")),
        _ => null,
    };

    public static string Dot(Words w) => w.Say("notation.signCatalogue.dotAfterANoteIt");

    public static string Tie(Words w) => w.Say("notation.signCatalogue.tieAnArcJoiningThe");

    public static string Grace(Words w) => w.Say("notation.signCatalogue.graceNoteTheSmallOne");

    public static string RepeatStart(Words w) => w.Say("notation.signCatalogue.repeatSignWithItsDots");

    public static string RepeatEnd(Words w) => w.Say("notation.signCatalogue.repeatSignWithItsDotsOn");

    public static string DoubleLine(Words w) => w.Say("notation.signCatalogue.doubleBarLineASection");

    public static string FinalLine(Words w) => w.Say("notation.signCatalogue.finalBarLineAThin");

    public static string Ending(Words w) => w.Say("notation.signCatalogue.endingsNumberedBracketsPlayThe");

    /// <summary>The sign an element of a bar is by itself: a rest, a tuplet, a slur, a tie between voices (<see cref="LayerTies"/>), a hairpin, an accent, a fermata, the pedal, a metronome mark, a finger, a chord name; null for another.</summary>
    public static (string Kind, string Text)? Element(XElement element, Words w) => element.Name.LocalName switch
    {
        "rest" or "mRest" => ("rest", w.Say("notation.signCatalogue.restSilenceForAsLong")),
        "tuplet" => Tuplet(DrawnSigns.Attribute(element, "num"), DrawnSigns.Attribute(element, "numbase"), w),
        "slur" => ("slur", w.Say("notation.signCatalogue.slurAnArcOverDifferent")),
        "tie" => ("tie", Tie(w)),
        "hairpin" => DrawnSigns.Attribute(element, "form") == "dim"
            ? ("diminuendo", w.Say("notation.signCatalogue.hairpinGraduallySofter"))
            : ("crescendo", w.Say("notation.signCatalogue.hairpinGraduallyLouder")),
        "artic" => DrawnSigns.Attribute(element, "artic") == "acc" ? ("accent", w.Say("notation.signCatalogue.accentThisNoteLouderThan")) : null,
        "fermata" => ("fermata", w.Say("notation.signCatalogue.fermataHoldTheNoteLonger")),
        "pedal" => ("pedal", w.Say("notation.signCatalogue.pedAndTheRightPedal")),
        "tempo" => Metronome(DrawnSigns.Attribute(element, "mm"), DrawnSigns.Attribute(element, "mm.dots") is not null, element.Value, w),
        "fing" => ("fingering", w.Say("notation.signCatalogue.numbersByTheNotesFingers")),
        "harm" => ("chordName", w.Say("notation.signCatalogue.lettersOverTheNotesThe")),
        _ => null,
    };

    /// <summary>A word written over or under the notes: "cresc.", "dim.", "rit.", "accel.", "a tempo"; null for another.</summary>
    public static (string Kind, string Text)? Word(string word, Words w) => word switch
    {
        "cresc." => ("crescendoWord", w.Say("notation.signCatalogue.crescGraduallyLouder")),
        "dim." => ("diminuendoWord", w.Say("notation.signCatalogue.dimGraduallySofter")),
        "rit." => ("ritardando", w.Say("notation.signCatalogue.ritGraduallySlower")),
        "accel." => ("accelerando", w.Say("notation.signCatalogue.accelGraduallyFaster")),
        "a tempo" => ("aTempo", w.Say("notation.signCatalogue.aTempoBackToThe")),
        _ => null,
    };

    /// <summary>"p, f: how loud: p soft, f loud"; «p, f — громкость: p — тихо, f — громко».</summary>
    public static string Dynamics(IReadOnlyList<string> levels, Words w)
    {
        string[] said = [.. levels.Select(level => (level, Meaning(level, w)) is (var mark, { } meaning) ? w.Say("notation.signCatalogue.markMeaning", ("mark", mark), ("meaning", meaning)) : level)];
        return w.Say("notation.signCatalogue.howLoud", ("levels", string.Join(", ", levels)), ("said", string.Join(", ", said)));
    }

    private static string? Meaning(string level, Words w) => level switch
    {
        "ppp" => w.Say("notation.signCatalogue.softest"),
        "pp" => w.Say("notation.signCatalogue.verySoft"),
        "p" => w.Say("notation.signCatalogue.soft"),
        "mp" => w.Say("notation.signCatalogue.moderatelySoft"),
        "mf" => w.Say("notation.signCatalogue.moderatelyLoud"),
        "f" => w.Say("notation.signCatalogue.loud"),
        "ff" => w.Say("notation.signCatalogue.veryLoud"),
        "fff" => w.Say("notation.signCatalogue.loudest"),
        "sf" or "sfz" => w.Say("notation.signCatalogue.thisNoteSharplyAccented"),
        _ => null,
    };

    /// <summary>"Triplet, 3 over the notes: three notes in the time of two"; another group "5 over the notes: 5 notes in the time of 4".</summary>
    private static (string Kind, string Text) Tuplet(string? num, string? numbase, Words w) => (num, numbase) is ("3", "2")
        ? ("triplet", w.Say("notation.signCatalogue.triplet3OverTheNotes"))
        : ($"tuplet{num}", w.Say("notation.signCatalogue.overTheNotesNotesIn", ("num", num), ("numbase", numbase), ("wholeOf", WholeOf(num))));

    private static int WholeOf(string? written) => int.TryParse(written, out int value) ? value : 0;

    /// <summary>"♩ = 72: the tempo, 72 quarter notes a minute"; «♩ ≈ 72: темп — 72 четверти в минуту», "≈" where the tempo is worked out.</summary>
    private static (string Kind, string Text) Metronome(string? mm, bool dotted, string written, Words w)
    {
        string mark = (dotted ? "♩." : "♩") + " " + written.Trim().TrimStart('', '', ' ');
        int perMinute = WholeOf(mm);
        return ("metronome", dotted
            ? w.Say("notation.signCatalogue.theTempoDottedQuartersA", ("mark", mark), ("perMinute", perMinute))
            : w.Say("notation.signCatalogue.theTempoQuarterNotesA", ("mark", mark), ("perMinute", perMinute)));
    }
}