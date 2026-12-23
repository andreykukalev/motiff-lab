using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>
/// One line of an answer read into words and links: each [[…]] becomes a link when it names a fact, a term or a place the
/// question's ground has (<see cref="AnswerGround"/>), and its words alone when it does not. What a link shows is the app's
/// name for a chord, a key or a place, so a link never says one thing and opens another.
/// </summary>
internal sealed partial class AnswerInlines
{
    private const string Closing = ".,;:!?)»”…";

    private readonly AnswerGround _ground;
    private readonly List<AnswerInline> _inlines = [];
    private readonly StringBuilder _plain = new();
    private string _rest;

    private AnswerInlines(string text, AnswerGround ground)
    {
        _rest = text;
        _ground = ground;
    }

    /// <summary>The words and links of <paramref name="text"/>; empty when nothing is left of it.</summary>
    public static IReadOnlyList<AnswerInline> Of(string text, AnswerGround ground)
    {
        var inlines = new AnswerInlines(text, ground);
        while (Link().Match(inlines._rest) is { Success: true } link)
        {
            inlines._plain.Append(inlines._rest[..link.Index]);
            inlines._rest = inlines._rest[(link.Index + link.Length)..];
            inlines.Resolve(link.Groups["target"].Value.Trim(), link.Groups["words"].Value.Trim());
        }

        inlines._plain.Append(inlines._rest);
        inlines.EndPlain();
        return inlines._inlines;
    }

    private void Resolve(string target, string words)
    {
        if (Places(target) is { } places)
        {
            foreach (string place in places)
            {
                AddPlace(_ground.Bars.Read(place)!.Value);
            }
        }
        else if (TermTarget().Match(target) is { Success: true } term)
        {
            AddTerm(term.Groups["id"].Value, words);
        }
        else if (Fact(FactPrefix().Replace(target, "")) is { } fact)
        {
            AddFact(fact.Id, fact.Item, words);
        }
        else if (words.Length > 0)
        {
            _plain.Append(words);
        }
        else
        {
            LeaveOut();
        }
    }

    /// <summary>The places of [[bars:2-4]], [[2-4]] or [[bars:2, 5-8]], as written; null when the target is none.</summary>
    private string[]? Places(string target)
    {
        string[] places = BarsPrefix().Replace(target, "").Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        return places.Length > 0 && places.All(place => _ground.Bars.Read(place) is not null) ? places : null;
    }

    private void AddPlace((AnswerPlace? Place, string Numerals) read)
    {
        if (_plain.Length == 0 && _inlines is [.., { Bars: not null }])
        {
            _plain.Append(", ");
        }

        DropRepeated(read.Numerals, read.Numerals.TrimEnd('.'), read.Numerals.Replace('–', '-'));
        if (read.Numerals.EndsWith('.') && _rest.StartsWith('.') && !_rest.StartsWith("..", StringComparison.Ordinal))
        {
            // «…в 4.»: the bar's own point is the sentence's (BarText.Ended).
            _rest = _rest[1..];
        }

        if (read.Place is { } place)
        {
            Add(new AnswerInline(read.Numerals) { Bars = place });
        }
        else
        {
            _plain.Append(read.Numerals);
        }
    }

    private void AddTerm(string id, string words)
    {
        if (!_ground.Terms.ContainsKey(id))
        {
            if (words.Length > 0)
            {
                _plain.Append(words);
            }
            else
            {
                LeaveOut();
            }

            return;
        }

        AnswerTerm term = AnswerTerms.Find(id)!;
        if (words.Length > 0 && !term.IsNamedBy(words))
        {
            _plain.Append(words);
            return;
        }

        string shown = words.Length > 0 ? words : term.Name(_ground.Words);
        DropRepeated(shown);
        Add(new AnswerInline(shown) { Term = id });
    }

    private void AddFact(string id, JsonElement fact, string words)
    {
        string? shows = AnswerGround.Text(fact, "shows");
        if (shows is not null && !Names(fact, shows, words))
        {
            DropRepeated(shows);
            Add(new AnswerInline(shows) { Fact = id });
        }
        else if (words.Length > 0)
        {
            Add(new AnswerInline(words) { Fact = id });
        }
        else
        {
            // A fact told in a sentence has no name to show: the word it was cited after carries the link.
            LeaveOut();
            string before = _plain.ToString();
            string word = LastWord().Match(before).Value;
            _plain.Length -= word.Length;
            _plain.Append(word.Length == 0 && before.Length > 0 && !char.IsWhiteSpace(before[^1]) ? " " : "");
            Add(new AnswerInline(word.Length > 0 ? word : AnswerGround.Text(fact, "text") ?? id) { Fact = id });
        }
    }

    /// <summary>Whether <paramref name="words"/> may stand for a fact the app shows as <paramref name="shows"/>: a chord or a key only by its name, another without numbers of the model's own.</summary>
    private static bool Names(JsonElement fact, string shows, string words) => words.Length > 0 && AnswerGround.Text(fact, "kind") switch
    {
        "chord" => words.Split(' ', StringSplitOptions.RemoveEmptyEntries).Contains(shows, StringComparer.Ordinal),
        "key" => WordForms.Has(words, shows),
        _ => !words.Any(char.IsDigit),
    };

    /// <summary>The fact with this id, or the first chord the app shows by this name.</summary>
    private (string Id, JsonElement Item)? Fact(string target) =>
        _ground.Facts.TryGetValue(target, out JsonElement known)
            ? (target, known)
            : _ground.Facts.Where(fact => AnswerGround.Text(fact.Value, "kind") == "chord" && AnswerGround.Text(fact.Value, "shows") == target)
                .Select(static fact => ((string, JsonElement)?)(fact.Key, fact.Value)).FirstOrDefault();

    /// <summary>«Am [[chord.2.1]]», «8 ([[bars:8]])»: the name written before the link is the link's own, so it is said once.</summary>
    private void DropRepeated(params string[] names)
    {
        string before = _plain.ToString();
        string bare = before.TrimEnd();
        bool enclosed = bare.EndsWith('(') && _rest.StartsWith(')');
        bare = enclosed ? bare[..^1].TrimEnd() : bare;
        if (names.FirstOrDefault(name => bare.EndsWith(name, StringComparison.OrdinalIgnoreCase) && (bare.Length == name.Length || !char.IsLetterOrDigit(bare[^(name.Length + 1)]) && bare[^(name.Length + 1)] is not ('.' or '–' or '-'))) is { } repeated)
        {
            _plain.Clear().Append(bare[..^repeated.Length]);
            _rest = enclosed ? _rest[1..] : _rest;
        }
    }

    /// <summary>A mark that shows nothing is left out with the space or the brackets it stood in.</summary>
    private void LeaveOut()
    {
        if (_plain.ToString().EndsWith('(') && _rest.StartsWith(')'))
        {
            _plain.Length--;
            _rest = _rest[1..];
        }

        if (_rest.Length == 0 || char.IsWhiteSpace(_rest[0]) || Closing.Contains(_rest[0], StringComparison.Ordinal))
        {
            _plain.Length = _plain.ToString().TrimEnd().Length;
        }
    }

    private void Add(AnswerInline inline)
    {
        EndPlain();
        _inlines.Add(inline);
    }

    private void EndPlain()
    {
        string plain = Brackets().Replace(_plain.ToString(), "");
        _plain.Clear();
        plain = _inlines.Count == 0 ? plain.TrimStart() : plain;
        if (plain.Length > 0)
        {
            _inlines.Add(new AnswerInline(plain));
        }
    }

    [GeneratedRegex(@"\[\[(?<target>[^\[\]|\n]{1,120})(?:\|(?<words>[^\[\]\n]{0,300}))?\]\]", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Link();

    [GeneratedRegex(@"^(?:bars?|такты?)\s*:\s*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex BarsPrefix();

    [GeneratedRegex(@"^term\s*[.:]\s*(?<id>[A-Za-z0-9]{1,40})$", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex TermTarget();

    [GeneratedRegex(@"^facts?\s*[.:]\s*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex FactPrefix();

    [GeneratedRegex(@"(?<![\p{L}\p{N}♯♭]-?)[\p{L}\p{N}♯♭]+(?:-[\p{L}\p{N}♯♭]+)*$", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex LastWord();

    /// <summary>What is left of a link that was never closed.</summary>
    [GeneratedRegex(@"\[\[|\]\]", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Brackets();
}