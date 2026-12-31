using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What is new in the piece and what comes again, in bars and in words (<see cref="SectionNovelty"/>; canvas VP-02, O-06).</summary>
internal static class SectionNoveltyAnswer
{
    /// <summary>
    /// structure's "novelty": {"new" (how many bars are new), "bars" (how many hold notes), "newPlaces" and "repeatPlaces" (their runs,
    /// each {onset, end}), "sections": the musician's, each its place (<see cref="OwnReadingAnswer.Place"/>) with "name" (or null), "text"
    /// («новых 14 из 24», «повтор начала»), "short" («14 из 24», where the row has no room) and "spoken"}.
    /// </summary>
    public static void Write(Utf8JsonWriter json, SessionPiece state)
    {
        MeterMap meter = state.Piece.Meter;
        IReadOnlyList<int> newBars = StructureAnalyzer.NewMaterialBars(state.Notes, meter);
        int[] bars = [.. state.Notes.Select(note => meter.BarAt(note.Span.Onset).Number).Distinct().Order()];
        json.WriteStartObject("novelty");
        json.WriteNumber("new", newBars.Count);
        json.WriteNumber("bars", bars.Length);
        Runs(json, "newPlaces", newBars, meter);
        Runs(json, "repeatPlaces", [.. bars.Except(newBars)], meter);
        IReadOnlyList<SectionNews> sections = SectionNovelty.Of(state.Notes, meter, newBars, state.Project.OwnReading.Sections);
        OwnReadingAnswer.List(json, "sections", sections, news =>
        {
            string text = Said(news, sections[0].Section, state, BarText.OnScreen(state.Words, meter));
            OwnReadingAnswer.Place(json, news.Section.Span, state);
            json.WriteString("name", news.Section.Name);
            json.WriteString("text", text);
            json.WriteString("short", Counts(news) ? state.Words.T($"{news.New} of {news.Bars}", $"{news.New} из {news.Bars}") : text);
            json.WriteString("spoken", Said(news, sections[0].Section, state, BarText.Spoken(state.Words)));
        });
        json.WriteEndObject();
    }

    private static void Runs(Utf8JsonWriter json, string name, IReadOnlyList<int> bars, MeterMap meter) => OwnReadingAnswer.List(json, name, Words.Runs(bars), run =>
    {
        json.WriteNumber("onset", meter.GetBar(run.First).Span.Onset.Value);
        json.WriteNumber("end", meter.GetBar(run.Last).Span.End.Value);
    });

    /// <summary>Whether its new bars are told by their number.</summary>
    private static bool Counts(SectionNews news) => news.Repeats is null && news.New > 0;

    private static string Said(SectionNews news, OwnSection first, SessionPiece state, BarText text)
    {
        Words words = state.Words;
        return news switch
        {
            { Bars: 0 } => words.T("no notes", "без нот"),
            _ when Counts(news) => words.T($"{news.New} of {news.Bars} new", $"новых {news.New} из {news.Bars}"),
            { Repeats: null } => words.T("heard before", "уже звучало раньше"),
            { Repeats: { } earlier } when earlier == first && earlier.Span.Onset <= state.Piece.Meter.GetBar(1).Span.Onset => words.T("the opening again", "повтор начала"),
            { Repeats.Name: { } name } => words.T($"“{name}” again", $"повтор раздела «{name}»"),
            { Repeats: { } earlier } => $"{words.T("again", "повтор")}: {text.Bars(OwnPlaces.Bars(state.Piece.Meter, earlier.Span), 1)}",
        };
    }
}