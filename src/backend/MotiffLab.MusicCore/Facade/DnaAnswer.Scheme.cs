using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Assistant;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The dna answer's harmony scheme (v1.19 «Схема гармонии», <see cref="HarmonyMap"/>), in the shape the lanes agreed.</summary>
internal static partial class DnaAnswer
{
    /// <summary>
    /// "harmonyMap": {"status", "stretches": [{"id", "section", "label", "sameAs", "passage", "lead", "kind", "key", "chords",
    /// "steps", "moves", "order", "descent"}]}; "notYet" with no stretches where the map has no scheme.
    /// </summary>
    private static void DnaHarmonyMap(Utf8JsonWriter json, HarmonyMap? map, Words words)
    {
        json.WriteStartObject("harmonyMap");
        json.WriteString("status", JsonWrite.Name(map?.Status ?? DnaStatus.NotYet));
        json.WriteStartArray("stretches");
        foreach (HarmonyStretch stretch in map?.Stretches ?? [])
        {
            json.WriteStartObject();
            json.WriteString("id", stretch.Id);
            json.WriteString("section", stretch.Section);
            json.WriteString("label", stretch.Label);
            json.WriteString("sameAs", stretch.SameAs);
            Answer.Passage(json, "passage", stretch.Span, stretch.FirstBar, stretch.LastBar);
            json.WriteString("lead", stretch.Lead);
            json.WriteString("kind", JsonWrite.Name(stretch.Kind));
            json.WriteString("key", stretch.Key);
            SchemeChords(json, stretch.Chords, words);
            SchemeSteps(json, stretch.Steps);
            SchemeMoves(json, stretch.Moves);
            SchemeOrder(json, stretch.Order);
            SchemeDescent(json, stretch.Descent);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>"chords": [{"id", "symbol", "variants", "voicings", "name", "degree", "function", "zone", "pull", "bars", "first", "voicing", "card"}].</summary>
    private static void SchemeChords(Utf8JsonWriter json, IReadOnlyList<MapChord> chords, Words words)
    {
        json.WriteStartArray("chords");
        foreach (MapChord chord in chords)
        {
            json.WriteStartObject();
            json.WriteString("id", chord.Id);
            json.WriteString("symbol", chord.Symbol);
            JsonWrite.Texts(json, "variants", chord.Variants);
            Voicings(json, "voicings", chord.Voicings);
            json.WriteString("name", chord.Name);
            json.WriteString("degree", chord.Degree);
            json.WriteString("function", JsonWrite.Name(chord.Function));
            json.WriteString("zone", JsonWrite.Name(chord.Zone));
            json.WriteString("pull", chord.Pull);
            json.WriteNumber("bars", chord.Bars);
            Answer.Passage(json, "first", chord.First.Span, chord.First.FirstBar, chord.First.LastBar);
            JsonWrite.Numbers(json, "voicing", chord.Voicing);
            SchemeCard(json, chord, words);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// "card": {"step", "alter", "type", "role"}: the node's chord as the app's one chord card takes it, as the Assistant's
    /// chord items give it (<see cref="DigestChord.Of"/>, read in the key of its first bar: the Reference's type, and its
    /// step and function there in words, "i · тоника"; "role" null where it has no step). The root is spelled by the
    /// chord's letters in that key, as the node's symbol is (Für Elise's B♭, where the key signature alone spells A♯).
    /// </summary>
    private static void SchemeCard(Utf8JsonWriter json, MapChord chord, Words words)
    {
        DigestChord card = DigestChord.Of(chord.Triad, chord.Key, chord.Key, words);
        SpelledName root = chord.Triad.SpelledIn(chord.Key)[0];
        json.WriteStartObject("card");
        json.WriteNumber("step", root.Step);
        json.WriteNumber("alter", root.Alter);
        json.WriteString("type", card.Type);
        json.WriteString("role", card.Numeral is null ? null : string.Join(" · ", new[] { card.Numeral, card.FunctionName }.OfType<string>()));
        json.WriteEndObject();
    }

    /// <summary>"steps": [{"from", "to", "count", "move"}].</summary>
    private static void SchemeSteps(Utf8JsonWriter json, IReadOnlyList<MapStep> steps)
    {
        json.WriteStartArray("steps");
        foreach (MapStep step in steps)
        {
            json.WriteStartObject();
            json.WriteString("from", step.From);
            json.WriteString("to", step.To);
            json.WriteNumber("count", step.Count);
            json.WriteString("move", step.Move);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"moves": [{"id", "name", "kind", "chords", "terms", "hand", "handWritten", "handWords", "where", "passages", "mei"}].</summary>
    private static void SchemeMoves(Utf8JsonWriter json, IReadOnlyList<MapMove> moves)
    {
        json.WriteStartArray("moves");
        foreach (MapMove move in moves)
        {
            json.WriteStartObject();
            json.WriteString("id", move.Id);
            json.WriteString("name", move.Name);
            json.WriteString("kind", JsonWrite.Name(move.Kind));
            JsonWrite.Texts(json, "chords", move.Chords);
            json.WriteString("terms", move.Terms);
            Voicings(json, "hand", move.Hand);
            json.WriteBoolean("handWritten", move.HandWritten);
            json.WriteString("handWords", move.HandWords);
            json.WriteString("where", move.Where);
            json.WriteStartArray("passages");
            foreach (ProgressionPassage passage in move.Passages)
            {
                Answer.Passage(json, null, passage.Span, passage.FirstBar, passage.LastBar);
            }

            json.WriteEndArray();
            json.WriteString("mei", move.Mei);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"order": [{"bar", "chord", "unsure", "close"}], «По порядку».</summary>
    private static void SchemeOrder(Utf8JsonWriter json, IReadOnlyList<MapBar> order)
    {
        json.WriteStartArray("order");
        foreach (MapBar bar in order)
        {
            json.WriteStartObject();
            json.WriteNumber("bar", bar.Bar);
            json.WriteString("chord", bar.Chord);
            json.WriteBoolean("unsure", bar.Unsure);
            json.WriteString("close", bar.Close switch
            {
                CloseKind.Full => "full",
                CloseKind.Half => "half",
                _ => null,
            });
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"descent": [{"chord", "symbol", "low", "at", "unsure"}], a descent's beads; empty for another kind.</summary>
    private static void SchemeDescent(Utf8JsonWriter json, IReadOnlyList<MapBead> descent)
    {
        json.WriteStartArray("descent");
        foreach (MapBead bead in descent)
        {
            json.WriteStartObject();
            json.WriteString("chord", bead.Chord);
            json.WriteString("symbol", bead.Symbol);
            json.WriteNumber("low", bead.Low);
            json.WriteNumber("at", bead.At);
            json.WriteBoolean("unsure", bead.Unsure);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>Voicings as arrays of MIDI numbers.</summary>
    private static void Voicings(Utf8JsonWriter json, string name, IReadOnlyList<IReadOnlyList<int>> voicings)
    {
        json.WriteStartArray(name);
        foreach (IReadOnlyList<int> voicing in voicings)
        {
            json.WriteStartArray();
            foreach (int pitch in voicing)
            {
                json.WriteNumberValue(pitch);
            }

            json.WriteEndArray();
        }

        json.WriteEndArray();
    }
}