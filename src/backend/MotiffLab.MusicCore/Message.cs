using System.Text;

namespace MotiffLab.MusicCore;

/// <summary>
/// A text of one language with the places its values go to, in the part of ICU MessageFormat the sentences need (0052):
/// <c>{name}</c> is a value; <c>{name, plural, =1 {…} one {…} few {…} many {…} other {…}}</c> chooses by a number, an exact
/// one first, then by <see cref="PluralRules"/>; <c>{name, select, yes {…} other {…}}</c> chooses by a word. Texts in braces
/// may hold values and choices of their own. An apostrophe and a <c>#</c> are plain text; a brace cannot be written.
/// </summary>
internal sealed class Message
{
    private readonly Part[] _parts;

    private Message(Part[] parts) => _parts = parts;

    /// <summary>The names of the values the text uses, those inside its choices too.</summary>
    public IEnumerable<string> Names => _parts.SelectMany(static part => part.Names).Distinct();

    /// <summary>The choices of the text by a number, each as the forms it gives.</summary>
    public IEnumerable<IReadOnlyCollection<string>> Plurals => _parts.OfType<Choice>().SelectMany(static choice => choice.Plurals);

    /// <summary>The message a text of a translation file stands for; a text that is not written by the rules above throws.</summary>
    public static Message Parse(string text)
    {
        int at = 0;
        Message message = Parse(text, ref at);
        return at == text.Length ? message : throw new FormatException($"A brace too many at {at} of “{text}”.");
    }

    /// <summary>Writes the text with its values.</summary>
    public void Write(StringBuilder into, ReadOnlySpan<(string Name, MessageValue Value)> values, TextLanguage language)
    {
        foreach (Part part in _parts)
        {
            part.Write(into, values, language);
        }
    }

    private static Message Parse(string text, ref int at)
    {
        List<Part> parts = [];
        while (at < text.Length && text[at] != '}')
        {
            if (text[at] == '{')
            {
                at++;
                parts.Add(ParsePlace(text, ref at));
                continue;
            }

            int from = at;
            at = text.AsSpan(at).IndexOfAny('{', '}') is >= 0 and int length ? at + length : text.Length;
            parts.Add(new Plain(text[from..at]));
        }

        return new Message([.. parts]);
    }

    // After the opening brace: a name, and for a choice its kind and its texts.
    private static Part ParsePlace(string text, ref int at)
    {
        string name = Until(text, ref at, ",}");
        if (text[at++] == '}')
        {
            return new Value(name);
        }

        string kind = Until(text, ref at, ",");
        at++;
        if (kind is not ("plural" or "select"))
        {
            throw new FormatException($"“{kind}” is not a choice in “{text}”.");
        }

        Dictionary<string, Message> texts = [];
        while (Until(text, ref at, "{}") is { Length: > 0 } when)
        {
            at++;
            texts.Add(when, Parse(text, ref at));
            Until(text, ref at, "}");
            at++;
        }

        at++;
        return new Choice(name, kind == "plural", texts);
    }

    private static string Until(string text, ref int at, string ends)
    {
        int length = text.AsSpan(at).IndexOfAny(ends);
        if (length < 0)
        {
            throw new FormatException($"A brace is not closed in “{text}”.");
        }

        at += length;
        return text[(at - length)..at].Trim();
    }

    private static MessageValue Find(string name, ReadOnlySpan<(string Name, MessageValue Value)> values)
    {
        foreach ((string each, MessageValue value) in values)
        {
            if (each == name)
            {
                return value;
            }
        }

        throw new FormatException($"The sentence has no value “{name}”.");
    }

    private abstract class Part
    {
        public abstract IEnumerable<string> Names { get; }

        public abstract void Write(StringBuilder into, ReadOnlySpan<(string Name, MessageValue Value)> values, TextLanguage language);
    }

    private sealed class Plain(string text) : Part
    {
        public override IEnumerable<string> Names => [];

        public override void Write(StringBuilder into, ReadOnlySpan<(string Name, MessageValue Value)> values, TextLanguage language) => into.Append(text);
    }

    private sealed class Value(string name) : Part
    {
        public override IEnumerable<string> Names => [name];

        public override void Write(StringBuilder into, ReadOnlySpan<(string Name, MessageValue Value)> values, TextLanguage language) =>
            into.Append(Find(name, values).Text);
    }

    private sealed class Choice(string name, bool byNumber, Dictionary<string, Message> texts) : Part
    {
        public override IEnumerable<string> Names => [name, .. texts.Values.SelectMany(static text => text.Names)];

        public IEnumerable<IReadOnlyCollection<string>> Plurals =>
            [.. byNumber ? [texts.Keys] : Array.Empty<IReadOnlyCollection<string>>(), .. texts.Values.SelectMany(static text => text.Plurals)];

        public override void Write(StringBuilder into, ReadOnlySpan<(string Name, MessageValue Value)> values, TextLanguage language)
        {
            MessageValue value = Find(name, values);
            Message? text = texts.GetValueOrDefault(byNumber ? $"={value.Text}" : value.Text)
                ?? (byNumber ? texts.GetValueOrDefault(PluralRules.FormOf(value.Number, language)) : null)
                ?? texts.GetValueOrDefault("other");
            (text ?? throw new FormatException($"No text for {name} = {value.Text}.")).Write(into, values, language);
        }
    }
}