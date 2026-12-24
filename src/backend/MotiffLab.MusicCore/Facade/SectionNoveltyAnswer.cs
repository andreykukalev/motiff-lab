using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What is new and what comes again by the musician's sections, in words (<see cref="SectionNovelty"/>; canvas O-06).</summary>
internal static class SectionNoveltyAnswer
{
    /// <summary>
    /// dna's "newBySections", left out with fewer than two sections of the musician's: {"headline" («Новое только в двух.»),
    /// "supports" («ваши разделы»), "sections": each its place (<see cref="OwnReadingAnswer.Place"/>) with "name" (or null), "bars" (those
    /// with notes), "new" (how many of them repeat nothing before the section), "kind" ("opening", "new", "repeat", "empty": no note starts in it), "text"
    /// («начало пьесы», «все новые», «новые, 22 из 23», «повтор начала»), "spoken"}}.
    /// </summary>
    public static void Write(Utf8JsonWriter json, SessionPiece state)
    {
        MeterMap meter = state.Piece.Meter;
        Words words = state.Words;
        IReadOnlyList<SectionNews> sections = SectionNovelty.Of(state.Notes, meter, state.Project.OwnReading.Sections);
        if (sections.Count == 0)
        {
            return;
        }

        json.WriteStartObject("newBySections");
        json.WriteString("headline", Headline(sections, words));
        Answer.Supports(json, [OwnSupports.Sections(words)]);
        OwnReadingAnswer.List(json, "sections", sections, news =>
        {
            OwnReadingAnswer.Place(json, news.Section.Span, state);
            json.WriteString("name", news.Section.Name);
            json.WriteNumber("bars", news.Bars);
            json.WriteNumber("new", news.New);
            json.WriteString("kind", news.Bars == 0 ? "empty" : news.Opening ? "opening" : news.IsNew ? "new" : "repeat");
            json.WriteString("text", Said(news, sections[0], meter, words, BarText.OnScreen(words, meter)));
            json.WriteString("spoken", Said(news, sections[0], meter, words, BarText.Spoken(words)));
        });
        json.WriteEndObject();
    }

    /// <summary>«Новое только в двух.»: the sections after the opening that are new.</summary>
    private static string Headline(IReadOnlyList<SectionNews> sections, Words words)
    {
        int fresh = sections.Count(static news => news.IsNew);
        bool opens = sections[0].Opening;
        return fresh == 0
            ? opens ? words.T("Only the opening is new.", "Новое только в начале.") : words.T("Nothing new: all of it is heard before.", "Нового нет: всё уже звучало раньше.")
            : fresh == sections.Count(static news => !news.Opening && news.Bars > 0)
                ? words.T("Every section brings something new.", "Новое в каждом разделе.")
                : words.T($"Only {InWords(fresh, words)} {(fresh == 1 ? "brings" : "bring")} something new.", $"Новое только в {InWords(fresh, words)}.");
    }

    private static string Said(SectionNews news, SectionNews first, MeterMap meter, Words words, BarText text) => news switch
    {
        { Bars: 0 } => words.T("no notes", "без нот"),
        { Opening: true } => words.T("the piece opens with it", "начало пьесы"),
        { IsNew: true } when news.New == news.Bars => words.T("all new", "все новые"),
        { IsNew: true } => words.T($"new, {news.New} of {news.Bars}", $"новые, {news.New} из {news.Bars}"),
        { Repeats: null } => words.T("heard before", "уже звучало раньше"),
        { Repeats: { } earlier } when first.Opening && earlier == first.Section => words.T("the opening again", "повтор начала"),
        { Repeats.Name: { } name } => words.T($"“{name}” again", $"повтор раздела «{name}»"),
        { Repeats: { } earlier } => $"{words.T("again", "повтор")}: {text.Bars(OwnPlaces.Bars(meter, earlier.Span), 1)}",
    };

    /// <summary>«двух»: a small count in words, in Russian after «в».</summary>
    private static string InWords(int count, Words words)
    {
        string[] said = words.IsRussian
            ? ["одном", "двух", "трёх", "четырёх", "пяти", "шести", "семи", "восьми", "девяти", "десяти"]
            : ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"];
        return count <= said.Length ? said[count - 1] : Words.Range(count, count);
    }
}