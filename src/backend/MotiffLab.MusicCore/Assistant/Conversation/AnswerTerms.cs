using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Conversation;

/// <summary>Where a term of <see cref="AnswerTerms"/> leads in the app: the Reference's tab, the piece map, or nowhere but its line.</summary>
public enum TermOpens
{
    /// <summary>Only the term's own line.</summary>
    None,

    /// <summary>The Reference's keys: the signatures, the circle of fifths and the key's card.</summary>
    Keys,

    /// <summary>A chord's card in the Reference, <see cref="AnswerTerm.Target"/> its type ("dominant7").</summary>
    Chord,

    /// <summary>A scale's card in the Reference, <see cref="AnswerTerm.Target"/> its form ("harmonicMinor").</summary>
    Scale,

    /// <summary>The Reference's explorer, <see cref="AnswerTerm.Target"/> its texture ("alberti").</summary>
    Explorer,

    /// <summary>The piece map, «Карта пьесы».</summary>
    Map,
}

/// <summary>A music term an answer may link: its id, its name and one line in both languages, and where it leads.</summary>
public sealed record AnswerTerm(string Id, string English, string Russian, string LineEnglish, string LineRussian, TermOpens Opens, string? Target = null)
{
    public string Name(Words words) => words.T(English, Russian);

    public string Line(Words words) => words.T(LineEnglish, LineRussian);

    /// <summary>
    /// Whether <paramref name="label"/> names this term, in either language and in any grammatical case: as many words as
    /// the name, each starting as the name's word does (<see cref="Stem"/>): «квинтового круга» names «квинтовый круг»,
    /// «тонику» names «тоника», «тональность» does not.
    /// </summary>
    public bool IsNamedBy(string label)
    {
        string[] words = Tokens(label);
        return Matches(words, Tokens(English)) || Matches(words, Tokens(Russian));
    }

    /// <summary>A word's letters that its cases keep: all but the last two of a long word, all but the last of a short one, a word of three whole.</summary>
    private static string Stem(string word) => word.Length >= 6 ? word[..^2] : word.Length >= 4 ? word[..^1] : word;

    private static bool Matches(string[] label, string[] name) =>
        label.Length == name.Length && label.Zip(name).All(static pair => pair.First.StartsWith(Stem(pair.Second), StringComparison.Ordinal));

    private static string[] Tokens(string text) => (text ?? "").ToLowerInvariant().Replace('ё', 'е').Split([' ', '-', ' '], StringSplitOptions.RemoveEmptyEntries);
}

/// <summary>
/// The closed list of music terms an answer of the assistant may turn into links (the Assistant links proposal, option А,
/// 2026-12-09): an answer writes [[term.id|its words]] where it uses a term, and the app shows those words as a link to the
/// term's line and to where it leads (<see cref="TermOpens"/>). Only the terms listed here, with the app's own line: the model
/// links words, never writes what a link says or opens. The device sends the list in a question's context
/// (<see cref="AssistantContext"/>, "terms"), so an answer to a device that does not send it shows the words as plain text.
/// </summary>
public static class AnswerTerms
{
    /// <summary>The terms, as an answer about a piece most often uses them.</summary>
    public static IReadOnlyList<AnswerTerm> All { get; } =
    [
        new("circleOfFifths", "circle of fifths", "квинтовый круг",
            "The keys in a ring, each a fifth from the next; neighbours share all their notes but one.",
            "Тональности по кругу, каждая на квинту от соседней; у соседей все звуки, кроме одного, общие.", TermOpens.Keys),
        new("keySignature", "key signature", "ключевые знаки",
            "The sharps or flats after the clef that hold for the whole piece.",
            "Диезы или бемоли после ключа, которые действуют во всей пьесе.", TermOpens.Keys),
        new("relativeKey", "relative key", "параллельная тональность",
            "A major and a minor key with the same key signature, like C major and A minor.",
            "Мажор и минор с одинаковыми ключевыми знаками, как до мажор и ля минор.", TermOpens.Keys),
        new("parallelKey", "parallel key", "одноимённая тональность",
            "A major and a minor key on the same tonic, like C major and C minor.",
            "Мажор и минор от одной тоники, как до мажор и до минор.", TermOpens.Keys),
        new("tonic", "tonic", "тоника",
            "The home note and chord of the key: where the music comes to rest.",
            "Главный звук и аккорд тональности: здесь музыка приходит к покою.", TermOpens.Keys),
        new("subdominant", "subdominant", "субдоминанта",
            "The chord on the fourth step: a move away from home, often before the dominant.",
            "Аккорд на четвёртой ступени: шаг в сторону от дома, часто перед доминантой.", TermOpens.Keys),
        new("dominant", "dominant", "доминанта",
            "The chord on the fifth step: the tension that pulls back to the tonic.",
            "Аккорд на пятой ступени: напряжение, которое тянет обратно к тонике.", TermOpens.Keys),
        new("triad", "triad", "трезвучие",
            "Three notes stacked in thirds: the root, the third and the fifth.",
            "Три звука по терциям: основной тон, терция и квинта.", TermOpens.Chord, "major"),
        new("seventhChord", "seventh chord", "септаккорд",
            "A triad with one more third on top: four notes.",
            "Трезвучие с ещё одной терцией сверху: четыре звука.", TermOpens.Chord, "dominant7"),
        new("dominantSeventh", "dominant seventh", "доминантсептаккорд",
            "The seventh chord on the fifth step; it pulls to the tonic hardest.",
            "Септаккорд на пятой ступени; тянет к тонике сильнее всего.", TermOpens.Chord, "dominant7"),
        new("inversion", "inversion", "обращение",
            "The same chord with another of its notes in the bass.",
            "Тот же аккорд, но в басу другой его звук.", TermOpens.Chord, "major"),
        new("harmonicMinor", "harmonic minor", "гармонический минор",
            "Minor with a raised seventh step, which makes its dominant major.",
            "Минор с повышенной седьмой ступенью: от неё доминанта становится мажорной.", TermOpens.Scale, "harmonicMinor"),
        new("melodicMinor", "melodic minor", "мелодический минор",
            "Minor with the sixth and seventh steps raised on the way up.",
            "Минор с повышенными шестой и седьмой ступенями при движении вверх.", TermOpens.Scale, "melodicMinor"),
        new("arpeggio", "arpeggio", "арпеджио",
            "A chord played one note after another.",
            "Аккорд, сыгранный по одному звуку.", TermOpens.Explorer, "arpeggio"),
        new("albertiBass", "Alberti bass", "альбертиевы басы",
            "A left-hand figure: the low, high, middle and high notes of a chord, over and over.",
            "Фигура левой руки: нижний, верхний, средний и снова верхний звук аккорда, по кругу.", TermOpens.Explorer, "alberti"),
        new("cadence", "cadence", "каденция",
            "The chords that close a phrase: a full close comes to the tonic, a half close stops on the dominant.",
            "Аккорды, которыми закрывается фраза: полная каденция приходит к тонике, половинная останавливается на доминанте.", TermOpens.Map),
        new("modulation", "modulation", "модуляция",
            "A move into another key that the music settles in for a while.",
            "Переход в другую тональность, в которой музыка на время закрепляется.", TermOpens.Map),
        new("form", "form", "форма",
            "How the piece is built from its sections: what returns and what is new.",
            "Как пьеса сложена из частей: что возвращается и что новое.", TermOpens.Map),
        new("motif", "motif", "мотив",
            "The shortest recognisable musical idea, which the piece repeats and changes.",
            "Самая короткая узнаваемая музыкальная мысль, которую пьеса повторяет и меняет.", TermOpens.Map),
        new("sequence", "sequence", "секвенция",
            "The same figure repeated a step higher or lower.",
            "Та же фигура, повторённая на ступень выше или ниже.", TermOpens.None),
        new("syncopation", "syncopation", "синкопа",
            "An accent on a weak beat or between beats, held over the strong one.",
            "Акцент на слабой доле или между долями, который переходит через сильную.", TermOpens.None),
        new("anacrusis", "upbeat", "затакт",
            "Notes before the first full bar that lead into it.",
            "Ноты перед первым полным тактом, которые ведут в него.", TermOpens.None),
        new("pedalPoint", "pedal point", "органный пункт",
            "A bass note held or repeated while the harmony above it changes.",
            "Бас, который держится или повторяется, пока гармония над ним меняется.", TermOpens.None),
    ];

    /// <summary>The term with this id, or null.</summary>
    public static AnswerTerm? Find(string? id) => All.FirstOrDefault(term => term.Id == id);

    /// <summary>
    /// The list a question's context carries, "terms": [{"id", "name", "line", "opens", "target"?}] in the player's language.
    /// It has no "ids", so the terms are never cited as facts.
    /// </summary>
    public static void Write(Utf8JsonWriter json, Words words)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartArray("terms");
        foreach (AnswerTerm term in All)
        {
            json.WriteStartObject();
            json.WriteString("id", term.Id);
            json.WriteString("name", term.Name(words));
            json.WriteString("line", term.Line(words));
            json.WriteString("opens", ToolSchema.Camel(term.Opens.ToString()));
            if (term.Target is not null)
            {
                json.WriteString("target", term.Target);
            }

            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>The ids of the terms <paramref name="context"/> lists: those an answer to it may link.</summary>
    public static IReadOnlySet<string> Offered(JsonElement context) =>
        context.ValueKind == JsonValueKind.Object && context.TryGetProperty("terms", out JsonElement terms) && terms.ValueKind == JsonValueKind.Array
            ? terms.EnumerateArray().Where(static term => term.ValueKind == JsonValueKind.Object && term.TryGetProperty("id", out JsonElement id) && id.ValueKind == JsonValueKind.String)
                .Select(static term => term.GetProperty("id").GetString()!).ToHashSet(StringComparer.Ordinal)
            : new HashSet<string>(StringComparer.Ordinal);
}
