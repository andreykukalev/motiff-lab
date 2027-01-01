using System.Runtime.CompilerServices;
using System.Text;
using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Tests;

/// <summary>The sentences by language (decision record 0052): how a message is written, and that the files of all languages and the code agree.</summary>
public sealed partial class MessagesTests
{
    private static readonly string[] s_readers =
    [
        "ActionPlace", "AnswerCheck", "AnswerInlines", "AnswerSources", "AssemblyWords", "BareNumbers", "ComposerNames", "DraftTools",
        "FileNameDetails", "MarkActions", "MusicianSaid", "NameText", "NamedNumbers", "NoteNames", "NumberedPlaces", "ObservationActions",
        "OwnSoundName", "PlaceLabels", "SectionCues", "SpokenNumbers", "TempoWords", "WordForms",
    ];

    private static readonly Dictionary<string, string[]?> s_used = Used();

    public static TheoryData<TextLanguage> Languages => [.. Enum.GetValues<TextLanguage>()];

    [Theory]
    [InlineData(TextLanguage.English, 1, "1 note")]
    [InlineData(TextLanguage.English, 21, "21 notes")]
    [InlineData(TextLanguage.Russian, 1, "1 нота")]
    [InlineData(TextLanguage.Russian, 3, "3 ноты")]
    [InlineData(TextLanguage.Russian, 12, "12 нот")]
    [InlineData(TextLanguage.Russian, 21, "21 нота")]
    public void A_plural_takes_the_form_of_its_language(TextLanguage language, int count, string expected) =>
        Assert.Equal(expected, Write(language == TextLanguage.Russian
            ? "{n} {n, plural, one {нота} few {ноты} many {нот}}"
            : "{n} {n, plural, one {note} other {notes}}", language, ("n", count)));

    [Theory]
    [InlineData(TextLanguage.English, "1.3 notes", "1 note")]
    [InlineData(TextLanguage.Russian, "1,3 ноты", "1 нота")]
    public void A_fraction_is_written_as_the_language_writes_it_and_takes_its_form(TextLanguage language, string fraction, string whole)
    {
        string text = language == TextLanguage.Russian ? "{n} {n, plural, one {нота} few {ноты} many {нот} other {ноты}}" : "{n} {n, plural, one {note} other {notes}}";
        Assert.Equal([fraction, whole], new[] { 1.3m, 1m }.Select(number => Write(text, language, ("n", new Words(language).Tenths(number)))));
    }

    [Fact]
    public void An_exact_number_wins_over_a_form() =>
        Assert.Equal("once", Write("{n, plural, =1 {once} one {{n} time} other {{n} times}}", TextLanguage.English, ("n", 1)));

    [Theory]
    [InlineData(true, "It's higher by 2 steps")]
    [InlineData(false, "It's lower by 2 steps")]
    public void A_choice_holds_values_and_choices_of_its_own(bool up, string expected) =>
        Assert.Equal(expected, Write("It's {up, select, yes {higher} other {lower}} by {n, plural, one {a step} other {{n} steps}}", TextLanguage.English, ("up", up), ("n", 2)));

    [Theory]
    [InlineData("{n")]
    [InlineData("n}")]
    [InlineData("{n, number}")]
    [InlineData("{n, plural, one {a}")]
    public void A_text_not_written_by_the_rules_is_refused(string text) => Assert.Throws<FormatException>(() => Message.Parse(text));

    [Fact]
    public void A_value_the_sentence_does_not_have_is_named() =>
        Assert.Contains("“bar”", Assert.Throws<FormatException>(() => Write("{bar}", TextLanguage.English)).Message, StringComparison.Ordinal);

    [Theory]
    [MemberData(nameof(Languages))]
    public void Every_language_has_the_same_texts_and_the_code_uses_each(TextLanguage language)
    {
        string[] keys = [.. Texts(language).Select(static text => text.Key).Order(StringComparer.Ordinal)];

        Assert.Equal(s_used.Keys.Order(StringComparer.Ordinal), keys);
        Assert.All(Texts(language), static text => Assert.False(string.IsNullOrWhiteSpace(text.Value), text.Key));
    }

    // A key kept in a table is said elsewhere, so the code beside it does not show its values.
    [Theory]
    [MemberData(nameof(Languages))]
    public void Every_text_reads_only_values_its_sentence_gives(TextLanguage language) => Assert.All(
        Texts(language).Where(static text => s_used[text.Key] is not null),
        static text => Assert.Subset(s_used[text.Key]!.ToHashSet(), Message.Parse(text.Value).Names.ToHashSet()));

    [Fact]
    public void Every_value_a_sentence_gives_is_read_in_some_language() => Assert.All(
        s_used,
        static used => Assert.Subset(
            Enum.GetValues<TextLanguage>().SelectMany(language => Message.Parse(Messages.Of(AreaOf(used.Key), language)[used.Key]).Names).ToHashSet(),
            (used.Value ?? []).ToHashSet()));

    // A text with one form of its language has them all; one that chooses by exact numbers alone says what any other number takes.
    [Theory]
    [MemberData(nameof(Languages))]
    public void Every_plural_gives_the_forms_of_its_language(TextLanguage language) => Assert.All(
        Texts(language).SelectMany(static text => Message.Parse(text.Value).Plurals.Select(forms => (text.Key, Forms: forms))),
        plural => Assert.Subset(
            plural.Forms.ToHashSet(),
            (plural.Forms.Any(static form => form[0] != '=' && form != "other") ? PluralRules.Forms(language) : ["other"]).ToHashSet()));

    // What the app says is in the translation files; the code names words of a language only to read what a musician, a file or
    // an answer says, and to put a name in its case.
    [Fact]
    public void Only_code_that_reads_words_names_them_in_Russian() => Assert.Equal(
        s_readers,
        Files().Where(static path => RussianLiteral().IsMatch(File.ReadAllText(path))).Select(static path => Path.GetFileNameWithoutExtension(path)).Order(StringComparer.Ordinal));

    // A number that may have a fraction (Words.Tenths) needs the form for one, which a whole number never takes in Russian.
    [Theory]
    [MemberData(nameof(Languages))]
    public void Every_plural_by_a_fraction_gives_its_form(TextLanguage language)
    {
        Dictionary<string, string> texts = new(Texts(language));
        string[] fractions = [.. Said().Where(static said => said.Arguments.Contains(".Tenths", StringComparison.Ordinal)).Select(static said => said.Key)];
        Assert.NotEmpty(fractions);
        Assert.All(fractions, key => Assert.All(Message.Parse(texts[key]).Plurals, static forms => Assert.Contains("other", forms)));
    }

    private static IEnumerable<KeyValuePair<string, string>> Texts(TextLanguage language) => Messages.Areas.SelectMany(area => Messages.Of(area, language));

    private static string AreaOf(string key) => key[..key.IndexOf('.', StringComparison.Ordinal)];

    private static string Write(string text, TextLanguage language, params ReadOnlySpan<(string Name, MessageValue Value)> values)
    {
        var into = new StringBuilder();
        Message.Parse(text).Write(into, values, language);
        return into.ToString();
    }

    // Every key the code says, with the names of the values given beside it; null for a key kept in a table and said without
    // values, which only its text tells from the name of a request.
    private static Dictionary<string, string[]?> Used()
    {
        HashSet<string> texts = [.. Texts(TextLanguage.English).Select(static text => text.Key)];
        var used = new Dictionary<string, string[]?>(StringComparer.Ordinal);
        foreach ((string key, string arguments) in Said())
        {
            string[] values = [.. ValueName().Matches(arguments).Select(static name => name.Groups["name"].Value)];
            used[key] = used.GetValueOrDefault(key) is { } before ? [.. before.Union(values)] : values;
        }

        foreach (string key in Sources().SelectMany(static source => Key().Matches(source)).Select(static key => key.Groups["key"].Value).Where(texts.Contains))
        {
            used.TryAdd(key, null);
        }

        return used;
    }

    // Each call of Say with a key of its own, and the rest of its arguments.
    private static IEnumerable<(string Key, string Arguments)> Said() => Sources().SelectMany(static source =>
        Key().Matches(source).Where(static key => key.Groups["say"].Success).Select(key => (key.Groups["key"].Value, Arguments(source, key.Index + key.Length))));

    // The rest of a call from after its first argument to the bracket that closes it, without the calls inside its values.
    private static string Arguments(string source, int from)
    {
        var own = new StringBuilder();
        int depth = 1;
        for (int at = from; depth > 0; at++)
        {
            depth += source[at] == '(' ? 1 : source[at] == ')' ? -1 : 0;
            if (depth <= 2)
            {
                own.Append(source[at]);
            }
        }

        return own.ToString();
    }

    private static IEnumerable<string> Sources() => Files().Select(File.ReadAllText);

    private static IEnumerable<string> Files() => Directory.EnumerateFiles(CorePath(), "*.cs", SearchOption.AllDirectories)
        .Where(static path => !path.Contains($"{Path.DirectorySeparatorChar}obj{Path.DirectorySeparatorChar}", StringComparison.Ordinal));

    /// <summary>The app's name is written once for the engine, as the iPad app has it, and no text says it itself.</summary>
    [Fact]
    public void The_apps_name_is_in_one_place()
    {
        string settings = File.ReadAllText(Path.Combine(CorePath(), "..", "..", "ipad", "App", "Config", "Base.xcconfig"));

        Assert.Contains($"\nMOTIFF_APP_NAME = {AppIdentity.Name}\n", settings, StringComparison.Ordinal);
        Assert.DoesNotContain(Directory.GetFiles(Path.Combine(CorePath(), "Text")), static file => File.ReadAllText(file).Contains(AppIdentity.Name, StringComparison.Ordinal));
        Assert.Contains(AppIdentity.Name, Words.English.Say("projects.projectFileException.thisIsNotAMotiff"), StringComparison.Ordinal);
    }

    private static string CorePath([CallerFilePath] string source = "") =>
        Path.Combine(Path.GetDirectoryName(source)!, "..", "..", "..", "..", "src", "backend", "MotiffLab.MusicCore");

    [GeneratedRegex("""^(?!\s*//).*["'][^"'\n]*[\u0400-\u04FF]""", RegexOptions.Multiline)]
    private static partial Regex RussianLiteral();

    [GeneratedRegex("""(?<say>Say\(\s*)?"(?<key>[a-z]\w*(\.\w+)+)"(?!\s*:)""")]
    private static partial Regex Key();

    [GeneratedRegex("""\("(?<name>\w+)",""")]
    private static partial Regex ValueName();
}