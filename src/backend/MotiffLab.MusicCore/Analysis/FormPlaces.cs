using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// A place of the piece named by its role in the form, the one rule the map names places by (v1.15; Andrei 2026-12-07
/// 20:53Z: bare bar numbers do not stick and say nothing of the structure, as «lines 50–70» of a novel would not): where
/// it sits in its section of the form (the start, the middle or the end, the first and last quarter of the section by
/// time), the end before a section that brings back a letter already heard, a phrase's end by the phrase's number in its
/// section, or a passage from one section into the next where both hold a quarter of it or more. The bars are the
/// caller's, said after it and small. Without a form it names nothing (empty): the callers say the bars. Only names; the
/// sections are <see cref="FormAnalyzer"/>'s. Pure.
/// </summary>
internal static class FormPlaces
{
    private enum Part
    {
        Start,
        Middle,
        End,
        Across,
    }

    /// <summary>Where a stretch lies: its part of <c>Section</c>, the section it goes on into (across), the section after (an end).</summary>
    private readonly record struct Where(Part Part, DnaSection Section, DnaSection? Next, bool Returns);

    private static readonly string[] s_ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"];

    private static readonly string[] s_russianOrdinals = ["первой", "второй", "третьей", "четвёртой", "пятой", "шестой", "седьмой", "восьмой", "девятой", "десятой"];

    /// <summary>"Middle of section B"; «Середина раздела B», «Конец раздела C, перед возвращением A», «Переход от A к B»; empty without a form.</summary>
    public static string Name(IReadOnlyList<DnaSection> form, TickSpan span, Words w) => Words.Capitalize(NameInLine(form, span, w));

    /// <summary>"middle of section B"; «середина раздела B»: <see cref="Name"/> said after other words, «Продолжить · середина раздела B»; empty without a form.</summary>
    public static string NameInLine(IReadOnlyList<DnaSection> form, TickSpan span, Words w) =>
        Of(form, span) is { } where ? Named(where, w) : "";

    /// <summary>"in the middle of section B"; «в середине раздела B», «на переходе от A к B»: the place inside a sentence; empty without a form.</summary>
    public static string In(IReadOnlyList<DnaSection> form, TickSpan span, Words w) =>
        Of(form, span) is not { } where ? ""
        : where.Part switch
        {
            Part.Across => w.T($"in the passage from {where.Section.Label} into {where.Next!.Label}", $"на переходе от {where.Section.Label} к {where.Next!.Label}"),
            Part.Start => w.T($"at the start of section {where.Section.Label}", $"в начале раздела {where.Section.Label}"),
            Part.Middle => w.T($"in the middle of section {where.Section.Label}", $"в середине раздела {where.Section.Label}"),
            _ => w.T($"at the end of section {where.Section.Label}", $"в конце раздела {where.Section.Label}") + Before(where, w),
        };

    /// <summary>"middle of B"; «середина B», «конец C», «переход A → B»: the place in a list of a line; empty without a form.</summary>
    public static string Short(IReadOnlyList<DnaSection> form, TickSpan span, Words w) =>
        Of(form, span) is not { } where ? ""
        : where.Part switch
        {
            Part.Across => $"{w.T("passage", "переход")} {where.Section.Label} → {where.Next!.Label}",
            Part.Start => $"{w.T("start of", "начало")} {where.Section.Label}",
            Part.Middle => $"{w.T("middle of", "середина")} {where.Section.Label}",
            _ => $"{w.T("end of", "конец")} {where.Section.Label}",
        };

    /// <summary>
    /// The end of <paramref name="phrase"/> by its number among <paramref name="phrases"/> that start in its section: "End of
    /// the first phrase of A"; «Конец первой фразы A»; the section's last phrase ends the section, «Конец раздела A, перед
    /// возвращением A». Empty without a form.
    /// </summary>
    public static string PhraseEnd(IReadOnlyList<DnaSection> form, IReadOnlyList<TickSpan> phrases, TickSpan phrase, Words w)
    {
        if (Holding(form, phrase.Onset) is not { } index)
        {
            return "";
        }

        DnaSection section = form[index];
        TickSpan[] inSection = [.. phrases.Where(other => other.Onset >= section.Span.Onset && other.Onset < section.Span.End).OrderBy(static other => other.Onset)];
        int number = Array.FindIndex(inSection, other => other.Onset == phrase.Onset) + 1;
        if (number == 0 || number == inSection.Length)
        {
            return Words.Capitalize(Named(new Where(Part.End, section, Next(form, index), Returns(form, index)), w));
        }

        return number <= s_ordinals.Length
            ? w.T($"End of the {s_ordinals[number - 1]} phrase of {section.Label}", $"Конец {s_russianOrdinals[number - 1]} фразы {section.Label}")
            : w.T($"End of phrase {number} of {section.Label}", $"Конец фразы {number} раздела {section.Label}");
    }

    private static string Named(Where where, Words w) => where.Part switch
    {
        Part.Across => w.T($"passage from {where.Section.Label} into {where.Next!.Label}", $"переход от {where.Section.Label} к {where.Next!.Label}"),
        Part.Start => w.T($"start of section {where.Section.Label}", $"начало раздела {where.Section.Label}"),
        Part.Middle => w.T($"middle of section {where.Section.Label}", $"середина раздела {where.Section.Label}"),
        _ => w.T($"end of section {where.Section.Label}", $"конец раздела {where.Section.Label}") + Before(where, w),
    };

    /// <summary>", before A returns"; «, перед возвращением A»; ", before A again"; «, перед повтором A» where the next section repeats this one's letter.</summary>
    private static string Before(Where where, Words w) =>
        where is { Returns: true, Next: { } next }
            ? Letter(next.Label) == Letter(where.Section.Label)
                ? w.T($", before {next.Label} again", $", перед повтором {next.Label}")
                : w.T($", before {next.Label} returns", $", перед возвращением {next.Label}")
            : "";

    /// <summary>
    /// Where <paramref name="span"/> lies in the form: across two sections when each holds a quarter of it or more, else in
    /// the one holding most of it, at its start or end where its middle lies in the section's first or last quarter.
    /// </summary>
    private static Where? Of(IReadOnlyList<DnaSection> form, TickSpan span)
    {
        long last = Math.Max(span.Onset.Value, span.End.Value - 1);
        if (Holding(form, span.Onset) is not { } first || Holding(form, new Tick(last)) is not { } end)
        {
            return null;
        }

        int index = first;
        if (end != first)
        {
            long length = Math.Max(1, span.End.Value - span.Onset.Value);
            long before = form[first].Span.End.Value - span.Onset.Value;
            long after = span.End.Value - form[end].Span.Onset.Value;
            if (end == first + 1 && before * 4 >= length && after * 4 >= length)
            {
                return new Where(Part.Across, form[first], form[end], false);
            }

            index = after > before ? end : first;
        }

        DnaSection section = form[index];
        long middle = (span.Onset.Value + span.End.Value) / 2;
        long from = middle - section.Span.Onset.Value;
        long whole = Math.Max(1, section.Span.End.Value - section.Span.Onset.Value);
        Part part = from * 4 < whole ? Part.Start : from * 4 > whole * 3 ? Part.End : Part.Middle;
        return new Where(part, section, Next(form, index), part == Part.End && Returns(form, index));
    }

    /// <summary>The section holding <paramref name="tick"/>: the last that starts at or before it, if it has not ended.</summary>
    private static int? Holding(IReadOnlyList<DnaSection> form, Tick tick)
    {
        for (int i = form.Count - 1; i >= 0; i--)
        {
            if (form[i].Span.Onset <= tick)
            {
                return tick < form[i].Span.End ? i : null;
            }
        }

        return null;
    }

    private static DnaSection? Next(IReadOnlyList<DnaSection> form, int index) => index + 1 < form.Count ? form[index + 1] : null;

    /// <summary>Whether the section after <paramref name="index"/> brings back a letter heard before it.</summary>
    private static bool Returns(IReadOnlyList<DnaSection> form, int index) =>
        index + 1 < form.Count && form.Take(index + 1).Any(earlier => Letter(earlier.Label) == Letter(form[index + 1].Label));

    /// <summary>"A" of "A′" or "A⁴": the letter without its primes.</summary>
    private static string Letter(string label) => string.Concat(label.TakeWhile(char.IsLetterOrDigit));
}