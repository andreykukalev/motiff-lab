using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The dna answer, Piece DNA (0018 section 11), «Карта пьесы» since v1.15: every lane, the main chords and «Сыграть сразу».
/// Its own class beside <see cref="Answer"/> (the shared shapes), so the map's many types stay out of that one.
/// </summary>
internal static class DnaAnswer
{
    /// <summary>
    /// Piece DNA (0018 section 11): every lane with its status (<c>notYet</c>, <c>partial</c>, <c>ready</c>), so the
    /// screen shows an empty state for a lane not analysed yet.
    /// </summary>
    /// <param name="playNow">The map's first section and the «Сыграть сразу» chips that run over it (<c>SelectionSession.PlayNow</c>); "playNow" null without it.</param>
    public static void Dna(Utf8JsonWriter json, PieceDna dna, Words words, Tick end = default, MeterMap? meter = null, (DnaSection Section, IReadOnlyList<string> Chips)? playNow = null)
    {
        json.WriteString("status", JsonWrite.Name(dna.Status));
        json.WriteString("summary", dna.Summary);
        json.WriteNumber("firstBar", dna.FirstBar);
        json.WriteNumber("lastBar", dna.LastBar);
        JsonWrite.Numbers(json, "barStarts", dna.BarStarts);
        DnaMeters(json, dna);
        DnaForm(json, dna, meter);
        DnaIdeas(json, dna);
        DnaKeys(json, dna, words);
        json.WriteStartObject("newMaterial");
        json.WriteString("status", JsonWrite.Name(dna.NewMaterialStatus));
        JsonWrite.Numbers(json, "bars", dna.NewMaterialBars);
        json.WriteEndObject();
        DnaHarmony(json, dna);
        DnaCircles(json, dna, words, end);
        Levels(json, "density", dna.DensityStatus, dna.Density);
        DnaRegister(json, dna);
        Levels(json, "dynamics", dna.DynamicsStatus, dna.Dynamics);
        DnaLeaps(json, dna);
        DnaPeak(json, dna);
        if (playNow is { } play)
        {
            json.WriteStartObject("playNow");
            json.WriteString("section", play.Section.Id);
            JsonWrite.Texts(json, "chips", play.Chips);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("playNow");
        }
    }

    private static void DnaForm(Utf8JsonWriter json, PieceDna dna, MeterMap? meter)
    {
        json.WriteStartObject("form");
        json.WriteString("status", JsonWrite.Name(dna.FormStatus));
        json.WriteStartArray("sections");
        foreach (DnaSection section in dna.Form)
        {
            json.WriteStartObject();
            Answer.FormSection(json, section, meter);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void DnaIdeas(Utf8JsonWriter json, PieceDna dna)
    {
        json.WriteStartObject("ideas");
        json.WriteString("status", JsonWrite.Name(dna.IdeasStatus));
        json.WriteStartArray("items");
        foreach (DnaIdea idea in dna.Ideas)
        {
            json.WriteStartObject();
            json.WriteString("id", idea.Id);
            json.WriteBoolean("fromSelection", idea.FromSelection);
            json.WriteString("title", idea.Title);
            json.WriteString("summary", idea.Summary);
            Answer.Passage(json, "passage", idea.Span, idea.FirstBar, idea.LastBar);
            JsonWrite.Texts(json, "noteIds", idea.NoteIds);
            json.WriteStartArray("occurrences");
            foreach (IdeaOccurrence occurrence in idea.Occurrences)
            {
                json.WriteStartObject();
                json.WriteString("kind", JsonWrite.Name(occurrence.Kind));
                Answer.Passage(json, "passage", occurrence.Span, occurrence.FirstBar, occurrence.LastBar);
                json.WriteNumber("transposition", occurrence.Transposition);
                JsonWrite.Texts(json, "noteIds", occurrence.NoteIds);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void DnaKeys(Utf8JsonWriter json, PieceDna dna, Words words)
    {
        json.WriteStartObject("keys");
        json.WriteString("status", JsonWrite.Name(dna.KeysStatus));
        json.WriteStartArray("spans");
        foreach (DnaKey key in dna.Keys)
        {
            json.WriteStartObject();
            Answer.MusicalKey(json, "key", key.Key);
            json.WriteString("label", key.Key.NameIn(words));
            json.WriteBoolean("modeInferred", key.ModeInferred);
            json.WriteBoolean("keyInferred", key.KeyInferred);
            Answer.Doubt(json, key.Doubt);
            Answer.Passage(json, "passage", key.Span, key.FirstBar, key.LastBar);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void DnaHarmony(Utf8JsonWriter json, PieceDna dna)
    {
        json.WriteStartObject("harmony");
        json.WriteString("status", JsonWrite.Name(dna.HarmonyStatus));
        json.WriteStartArray("bars");
        foreach (DnaChord chord in dna.Harmony)
        {
            json.WriteStartObject();
            json.WriteNumber("bar", chord.Bar);
            json.WriteString("symbol", chord.Symbol);
            json.WriteBoolean("clear", chord.Clear);
            json.WriteString("degree", chord.Degree);
            json.WriteString("function", JsonWrite.Name(chord.Function));
            Answer.Doubt(json, chord.Doubt);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        DnaMainChords(json, "main", MainChords.Of(dna, dna.FirstBar, dna.LastBar));
        json.WriteStartArray("sections");
        foreach (DnaSection section in dna.Form)
        {
            json.WriteStartObject();
            json.WriteString("id", section.Id);
            json.WriteBoolean("clear", MainChords.AreClear(dna, section.FirstBar, section.LastBar));
            DnaMainChords(json, "main", MainChords.Of(dna, section.FirstBar, section.LastBar));
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteStartArray("cadences");
        foreach (DnaCadence cadence in dna.Cadences)
        {
            json.WriteStartObject();
            json.WriteNumber("bar", cadence.Bar);
            json.WriteNumber("at", cadence.At.Value);
            json.WriteString("kind", cadence.Kind == CloseKind.Full ? "full" : "half");
            json.WriteString("explanation", cadence.Explanation);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>The chords a stretch is built on (<see cref="MainChords"/>): [{"symbol", "degree", "function", "bars"}], the most held first.</summary>
    private static void DnaMainChords(Utf8JsonWriter json, string name, IReadOnlyList<MainChord> chords)
    {
        json.WriteStartArray(name);
        foreach (MainChord chord in chords)
        {
            json.WriteStartObject();
            json.WriteString("symbol", chord.Symbol);
            json.WriteString("degree", chord.Degree);
            json.WriteString("function", JsonWrite.Name(chord.Function));
            JsonWrite.Numbers(json, "bars", chord.Bars);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"meter": {"spans": [{"signature": "3/8", "firstBar", "lastBar"}]}, the time signatures in bar order.</summary>
    private static void DnaMeters(Utf8JsonWriter json, PieceDna dna)
    {
        json.WriteStartObject("meter");
        json.WriteStartArray("spans");
        foreach (DnaMeter span in dna.Meter)
        {
            json.WriteStartObject();
            json.WriteString("signature", span.Signature.ToString());
            json.WriteNumber("firstBar", span.FirstBar);
            json.WriteNumber("lastBar", span.LastBar);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>"leaps": [{"hand" ("left", "right"), "passage", "count", "largest" (semitones), "inferred", "text"}], the most jumps first (<see cref="HandLeaps"/>).</summary>
    private static void DnaLeaps(Utf8JsonWriter json, PieceDna dna)
    {
        json.WriteStartArray("leaps");
        foreach (LeapPlace place in dna.Leaps)
        {
            json.WriteStartObject();
            json.WriteString("hand", JsonWrite.Name(place.Hand));
            Answer.Passage(json, "passage", place.Span, place.FirstBar, place.LastBar);
            json.WriteNumber("count", place.Count);
            json.WriteNumber("largest", place.Largest);
            json.WriteBoolean("inferred", place.Inferred);
            json.WriteString("text", Words.Capitalize(place.Text));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"peak": {"firstBar", "lastBar", "why" (of "highest", "busiest", "loudest"), "text"}, or null where the map's measures never meet.</summary>
    private static void DnaPeak(Utf8JsonWriter json, PieceDna dna)
    {
        if (dna.Peak is not { } peak)
        {
            json.WriteNull("peak");
            return;
        }

        json.WriteStartObject("peak");
        json.WriteNumber("firstBar", peak.FirstBar);
        json.WriteNumber("lastBar", peak.LastBar);
        JsonWrite.Texts(json, "why", [.. peak.Why.Select(JsonWrite.Name)]);
        json.WriteString("text", peak.Text);
        json.WriteEndObject();
    }

    private static void DnaCircles(Utf8JsonWriter json, PieceDna dna, Words words, Tick end)
    {
        json.WriteStartArray("circles");
        foreach (DnaCircle circle in dna.Circles)
        {
            json.WriteStartObject();
            json.WriteString("id", circle.Id);
            json.WriteString("label", circle.Label);
            Answer.Passage(json, "passage", circle.Span, circle.FirstBar, circle.LastBar);
            if (circle.From is { } from)
            {
                Answer.MusicalKey(json, "from", from);
                json.WriteString("fromName", from.NameIn(words));
                json.WriteNumber("fromPosition", circle.FromPosition ?? 0);
            }

            Answer.Doubt(json, circle.Doubt);
            Answer.Circle(json, circle.Circle, circle.Span.Onset, end == default ? null : end);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void DnaRegister(Utf8JsonWriter json, PieceDna dna)
    {
        json.WriteStartObject("register");
        json.WriteString("status", JsonWrite.Name(dna.DensityStatus));
        json.WriteStartArray("bars");
        foreach (DnaRange range in dna.Register)
        {
            json.WriteStartObject();
            json.WriteNumber("bar", range.Bar);
            json.WriteNumber("low", range.Low);
            json.WriteNumber("high", range.High);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void Levels(Utf8JsonWriter json, string name, DnaStatus status, IReadOnlyList<DnaBarLevel> levels)
    {
        json.WriteStartObject(name);
        json.WriteString("status", JsonWrite.Name(status));
        json.WriteStartArray("bars");
        foreach (DnaBarLevel level in levels)
        {
            json.WriteStartObject();
            json.WriteNumber("bar", level.Bar);
            json.WriteNumber("value", level.Value);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}