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
    public static string EveryLine(Words w) => w.T("at the start of each line", "в начале каждой строки");

    /// <summary>"Time signature 3/8: 3 eighths a bar, count to 3"; «Размер 3/8: в такте 3 восьмых, считайте до 3».</summary>
    public static string Meter(int count, int unit, Words w)
    {
        (string one, string many, string ruOne, string ruFew, string ruMany) = unit switch
        {
            1 => ("whole note", "whole notes", "целая", "целых", "целых"),
            2 => ("half note", "half notes", "половинная", "половинных", "половинных"),
            4 => ("quarter", "quarters", "четверть", "четверти", "четвертей"),
            8 => ("eighth", "eighths", "восьмая", "восьмых", "восьмых"),
            16 => ("sixteenth", "sixteenths", "шестнадцатая", "шестнадцатых", "шестнадцатых"),
            _ => ($"1/{unit} note", $"1/{unit} notes", $"1/{unit}", $"1/{unit}", $"1/{unit}"),
        };
        return w.T(
            $"Time signature {count}/{unit}: {count} {(count == 1 ? one : many)} a bar, count to {count}",
            $"Размер {count}/{unit}: в такте {count} {Words.RussianForm(count, ruOne, ruFew, ruMany)}, считайте до {count}");
    }

    /// <summary>The note on a step (0 for C) as the musician names notes: "G"; «соль».</summary>
    private static string Named(int step, Words w) => NoteNames.Name(new SpelledPitch(step, 0, 0), w.Notes, octave: false);

    /// <summary>A clef by its kind: "treble", "bass", "trebleOctave" (a guitar's), "tablature".</summary>
    public static string Clef(string kind, Words w) => kind switch
    {
        "treble" => w.T($"Treble clef: the note on the second line from the bottom is the {Named(4, w)} above middle C", $"Скрипичный ключ: нота на второй линии снизу — {Named(4, w)} первой октавы"),
        "bass" => w.T($"Bass clef: the note on the fourth line from the bottom is the {Named(3, w)} below middle C", $"Басовый ключ: нота на четвёртой линии снизу — {Named(3, w)} малой октавы"),
        "trebleOctave" => w.T("Treble clef with an 8 below: the notes sound an octave lower than written", "Скрипичный ключ с восьмёркой внизу: ноты звучат на октаву ниже написанного"),
        _ => w.T("Tablature: the lines are the strings, the numbers the frets", "Табулатура: линии — струны, числа — лады"),
    };

    /// <summary>
    /// "2 flats in the key signature (B, E): these notes are a semitone lower throughout unless marked"; a change says it is
    /// new, or that the key signature is cancelled.
    /// </summary>
    public static string Key(int fifths, bool changed, Words w)
    {
        if (fifths == 0)
        {
            return w.T("Key signature cancelled: no sharps or flats from here", "Ключевые знаки отменены: дальше без диезов и бемолей");
        }

        int count = Math.Abs(fifths);
        IEnumerable<int> steps = fifths > 0 ? s_sharps.Take(count) : s_sharps.Reverse().Take(count);
        string notes = string.Join(", ", steps.Select(step => Named(step, w)));
        string what = fifths > 0
            ? w.T($"{w.Count(count, "sharp", "sharps", "диез", "диеза", "диезов")} ({notes}): these notes are a semitone higher", $"{w.Count(count, "", "", "диез", "диеза", "диезов")} ({notes}): эти ноты на полтона выше")
            : w.T($"{w.Count(count, "flat", "flats", "бемоль", "бемоля", "бемолей")} ({notes}): these notes are a semitone lower", $"{w.Count(count, "", "", "бемоль", "бемоля", "бемолей")} ({notes}): эти ноты на полтона ниже");
        return changed
            ? w.T($"New key signature, {what} from here", $"Новые ключевые знаки, {what} дальше")
            : w.T($"Key signature, {what} throughout, unless marked otherwise", $"Ключевые знаки, {what} везде, пока не сказано иначе");
    }

    /// <summary>A written accidental, MEI's "s", "f", "n", "x" or "ff"; null for another.</summary>
    public static (string Kind, string Text)? Accidental(string accid, Words w) => accid switch
    {
        "s" => ("sharp", w.T("♯ sharp: the note a semitone higher, to the end of the bar", "♯ диез: нота на полтона выше, до конца такта")),
        "f" => ("flat", w.T("♭ flat: the note a semitone lower, to the end of the bar", "♭ бемоль: нота на полтона ниже, до конца такта")),
        "n" => ("natural", w.T("♮ natural: cancels a sharp or flat, to the end of the bar", "♮ бекар: отменяет диез или бемоль, до конца такта")),
        "x" => ("doubleSharp", w.T("𝄪 double sharp: the note a whole tone higher", "𝄪 дубль-диез: нота на целый тон выше")),
        "ff" => ("doubleFlat", w.T("𝄫 double flat: the note a whole tone lower", "𝄫 дубль-бемоль: нота на целый тон ниже")),
        _ => null,
    };

    public static string Dot(Words w) => w.T("Dot after a note: it lasts half as long again", "Точка после ноты: нота длиннее на половину");

    public static string Tie(Words w) => w.T("Tie: an arc joining the same note, held on, the second not struck", "Залиговка: дуга между одинаковыми нотами, вторую не играть, а держать");

    public static string Grace(Words w) => w.T("Grace note: the small one, played quickly just before the main note", "Форшлаг: маленькая нота, сыграть быстро, перед основной");

    public static string RepeatStart(Words w) => w.T("Repeat sign with its dots on the right: the repeated part starts here", "Знак повтора, точки справа: отсюда начинается повторяемое место");

    public static string RepeatEnd(Words w) => w.T(
        "Repeat sign with its dots on the left: go back to the sign with dots on the right, or to the beginning if there is none, and play once more",
        "Знак повтора, точки слева: вернуться к знаку с точками справа, а если его нет, к началу, и сыграть ещё раз");

    public static string DoubleLine(Words w) => w.T("Double bar line: a section ends here", "Двойная тактовая черта: здесь кончается раздел");

    public static string FinalLine(Words w) => w.T("Final bar line: a thin and a thick line, the piece or a movement ends here", "Заключительная тактовая черта: тонкая и толстая линии, здесь кончается пьеса или её часть");

    public static string Ending(Words w) => w.T(
        "Endings: numbered brackets, play the bars under 1 the first time, and on the repeat skip them for the bars under 2",
        "Вольты: скобки с цифрами, в первый раз играть такты под цифрой 1, при повторе вместо них такты под цифрой 2");

    /// <summary>The sign an element of a bar is by itself: a rest, a tuplet, a slur, a tie between voices (<see cref="LayerTies"/>), a hairpin, an accent, a fermata, the pedal, a metronome mark, a finger, a chord name; null for another.</summary>
    public static (string Kind, string Text)? Element(XElement element, Words w) => element.Name.LocalName switch
    {
        "rest" or "mRest" => ("rest", w.T("Rest: silence for as long as that note would last", "Пауза: молчать столько, сколько длилась бы такая нота")),
        "tuplet" => Tuplet(DrawnSigns.Attribute(element, "num"), DrawnSigns.Attribute(element, "numbase"), w),
        "slur" => ("slur", w.T("Slur: an arc over different notes, played smoothly joined", "Лига: дуга над разными нотами, играть их связно")),
        "tie" => ("tie", Tie(w)),
        "hairpin" => DrawnSigns.Attribute(element, "form") == "dim"
            ? ("diminuendo", w.T("Hairpin >: gradually softer", "Вилка >: постепенно тише"))
            : ("crescendo", w.T("Hairpin <: gradually louder", "Вилка <: постепенно громче")),
        "artic" => DrawnSigns.Attribute(element, "artic") == "acc" ? ("accent", w.T("Accent >: this note louder than the others", "Акцент >: эту ноту громче соседних")) : null,
        "fermata" => ("fermata", w.T("Fermata: hold the note longer, as long as feels right", "Фермата: задержать ноту дольше, сколько хочется")),
        "pedal" => ("pedal", w.T("Ped. and *: the right pedal, down at Ped., up at *", "Ped. и *: правая педаль — нажать на Ped., отпустить на *")),
        "tempo" => Metronome(DrawnSigns.Attribute(element, "mm"), DrawnSigns.Attribute(element, "mm.dots") is not null, element.Value, w),
        "fing" => ("fingering", w.T("Numbers by the notes: fingers, 1 the thumb, 5 the little finger", "Цифры у нот: пальцы, 1 — большой, 5 — мизинец")),
        "harm" => ("chordName", w.T("Letters over the notes: the chords' names", "Буквы над нотами: названия аккордов")),
        _ => null,
    };

    /// <summary>A word written over or under the notes: "cresc.", "dim.", "rit.", "accel.", "a tempo"; null for another.</summary>
    public static (string Kind, string Text)? Word(string word, Words w) => word switch
    {
        "cresc." => ("crescendoWord", w.T("cresc.: gradually louder", "cresc.: постепенно громче")),
        "dim." => ("diminuendoWord", w.T("dim.: gradually softer", "dim.: постепенно тише")),
        "rit." => ("ritardando", w.T("rit.: gradually slower", "rit.: постепенно замедлять")),
        "accel." => ("accelerando", w.T("accel.: gradually faster", "accel.: постепенно ускорять")),
        "a tempo" => ("aTempo", w.T("a tempo: back to the tempo before", "a tempo: вернуться к прежнему темпу")),
        _ => null,
    };

    /// <summary>"p, f: how loud: p soft, f loud"; «p, f — громкость: p — тихо, f — громко».</summary>
    public static string Dynamics(IReadOnlyList<string> levels, Words w)
    {
        string[] said = [.. levels.Select(level => (level, Meaning(level, w)) is (var mark, { } meaning) ? w.T($"{mark} {meaning}", $"{mark} — {meaning}") : level)];
        return w.T($"{string.Join(", ", levels)}: how loud, {string.Join(", ", said)}", $"{string.Join(", ", levels)}: громкость, {string.Join(", ", said)}");
    }

    private static string? Meaning(string level, Words w) => level switch
    {
        "ppp" => w.T("softest", "очень-очень тихо"),
        "pp" => w.T("very soft", "очень тихо"),
        "p" => w.T("soft", "тихо"),
        "mp" => w.T("moderately soft", "не очень тихо"),
        "mf" => w.T("moderately loud", "не очень громко"),
        "f" => w.T("loud", "громко"),
        "ff" => w.T("very loud", "очень громко"),
        "fff" => w.T("loudest", "очень-очень громко"),
        "sf" or "sfz" => w.T("this note sharply accented", "эту ноту резко выделить"),
        _ => null,
    };

    /// <summary>"Triplet, 3 over the notes: three notes in the time of two"; another group "5 over the notes: 5 notes in the time of 4".</summary>
    private static (string Kind, string Text) Tuplet(string? num, string? numbase, Words w) => (num, numbase) is ("3", "2")
        ? ("triplet", w.T("Triplet, 3 over the notes: three notes in the time of two", "Триоль, 3 над нотами: три ноты в длительность двух"))
        : ($"tuplet{num}", w.T($"{num} over the notes: {num} notes in the time of {numbase}", $"{num} над нотами: {num} {Words.RussianForm(int.TryParse(num, out int notes) ? notes : 0, "нота", "ноты", "нот")} в длительность {numbase}"));

    /// <summary>"♩ = 72: the tempo, 72 quarter notes a minute"; «♩ ≈ 72: темп — 72 четверти в минуту», "≈" where the tempo is worked out.</summary>
    private static (string Kind, string Text) Metronome(string? mm, bool dotted, string written, Words w)
    {
        string mark = (dotted ? "♩." : "♩") + " " + written.Trim().TrimStart('', '', ' ');
        int perMinute = int.TryParse(mm, out int value) ? value : 0;
        return ("metronome", dotted
            ? w.T($"{mark}: the tempo, {perMinute} dotted quarters a minute", $"{mark}: темп — {perMinute} {Words.RussianForm(perMinute, "четверть", "четверти", "четвертей")} с точкой в минуту")
            : w.T($"{mark}: the tempo, {perMinute} quarter notes a minute", $"{mark}: темп — {perMinute} {Words.RussianForm(perMinute, "четверть", "четверти", "четвертей")} в минуту"));
    }
}