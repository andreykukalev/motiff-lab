using System.Text.Json;

using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The map's keys as dna answers them, and the mark of what in the map is the musician's.</summary>
internal static class DnaKeysAnswer
{
    /// <summary>"own": true on a key or a chord the musician gave (decision record 0046); left out on one the app read.</summary>
    public static void Own(Utf8JsonWriter json, bool own)
    {
        if (own)
        {
            json.WriteBoolean("own", true);
        }
    }

    /// <summary>"keys": {"status", "spans": each key with "label", what of it is inferred, "own", "doubt" and its "passage"}.</summary>
    public static void Write(Utf8JsonWriter json, PieceDna dna, Words words)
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
            Own(json, key.Own);
            Answer.Doubt(json, key.Doubt);
            Answer.Passage(json, "passage", key.Span, key.FirstBar, key.LastBar);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}