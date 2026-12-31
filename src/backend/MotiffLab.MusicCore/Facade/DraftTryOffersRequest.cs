using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What the panel «Изменить пробу» shows of a row of the draft (build 1.37, #1147; canvas B-30, B-46). Changes nothing: <c>drafts.try</c> makes the change.</summary>
internal static class DraftTryOffersRequest
{
    /// <summary>
    /// What can be changed in the row "variant" (as drafts.lanes names it, what is written when none) of the place "place"
    /// (its first when none) of the draft "draft", each change over the others the row has: "draft", "place", "variant";
    /// "reason", why nothing of it can be changed, in words, and then nothing else, else null; "patterns" and "rhythms", in the panel's order, [{"change" (as drafts.try
    /// takes it), "chosen", "reason" (why the notes cannot take it, null when they can), "bars" (the numbers of the first
    /// and last bar it would have, for a rhythm that makes them more or fewer, else null)}]; "explanation", what the chosen
    /// rhythm did, in words, null as written; "meter", the other meter chosen, else null; "meters" [[6, 8], …], those of «Другой размер», the likeliest first;
    /// "rhythmOnly" and "ornaments" {"on", "reason" (why it cannot be switched, null when it can)}; "octave" and "semitones"
    /// {"by", "down", "up" (whether it goes further)}, the second with "key", the try's key by name, null where the piece states none.
    /// </summary>
    public static string Offers(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        string row = request.Text("variant") ?? place.Base;
        TryOffers? offers = null;
        string? reason = null;
        try
        {
            (TryRecipe recipe, SourceMusic start) = DraftTries.Changing(draft, place.Id, row, owner.Words);
            offers = new TryOffers(recipe, start, owner.Words);
        }
        catch (KeyNotFoundException missing)
        {
            throw FacadeException.BadRequest(missing.Message);
        }
        catch (InvalidOperationException refused)
        {
            reason = refused.Message;
        }

        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", place.Id);
            json.WriteString("variant", row);
            json.WriteString("reason", reason);
            if (offers is not null)
            {
                Write(json, offers, place.BaseVariant.From.Bars?.First ?? place.BaseVariant.Music.NumberOf(0), owner.Words);
            }
        });
    }

    private static void Write(Utf8JsonWriter json, TryOffers offers, int first, Words words)
    {
        TryRecipe recipe = offers.Recipe;
        IReadOnlyList<TryOffer<TryRhythm>> rhythms = offers.Rhythms();
        List(json, "patterns", offers.Patterns(), recipe.Pattern, static _ => false);
        List(json, "rhythms", rhythms, recipe.Rhythm, static rhythm => rhythm is TryRhythm.Longer or TryRhythm.Shorter);
        json.WriteString("explanation", rhythms.First(static each => each.Change == TryRhythm.AsWritten).Music is { } before && rhythms.First(each => each.Change == recipe.Rhythm).Music is { } after
            ? TryExplained.Rhythm(recipe, before, after, first, words)
            : null);
        if (recipe.Meter is { } chosen)
        {
            JsonWrite.Numbers(json, "meter", [chosen.Numerator, chosen.Denominator]);
        }
        else
        {
            json.WriteNull("meter");
        }

        json.WriteStartArray("meters");
        foreach (TimeSignature meter in offers.Meters)
        {
            json.WriteStartArray();
            json.WriteNumberValue(meter.Numerator);
            json.WriteNumberValue(meter.Denominator);
            json.WriteEndArray();
        }

        json.WriteEndArray();
        Switch(json, "rhythmOnly", recipe.RhythmOnly, recipe.RhythmOnly ? null : offers.RhythmOnly().Reason);
        Switch(json, "ornaments", recipe.Ornaments, recipe.Ornaments ? offers.WithoutOrnaments().Reason : null);
        Moves(json, "octave", recipe.Octave, offers.Octaves());
        json.WriteEndObject();
        Moves(json, "semitones", recipe.Semitones, offers.Semitones());
        json.WriteString("key", offers.Key() is { } key ? key.NameIn(words) : null);
        json.WriteEndObject();
    }

    private static void List<T>(Utf8JsonWriter json, string name, IReadOnlyList<TryOffer<T>> offers, T chosen, Func<T, bool> countsBars)
        where T : struct, Enum => OwnReadingAnswer.List(json, name, offers, offer =>
        {
            json.WriteString("change", JsonWrite.Name(offer.Change));
            json.WriteBoolean("chosen", offer.Change.Equals(chosen));
            json.WriteString("reason", offer.Reason);
            if (offer.Music is { Bars.Count: > 0 } music && countsBars(offer.Change))
            {
                JsonWrite.Numbers(json, "bars", [music.NumberOf(0), music.NumberOf(music.Bars.Count - 1)]);
            }
            else
            {
                json.WriteNull("bars");
            }
        });

    private static void Switch(Utf8JsonWriter json, string name, bool on, string? reason)
    {
        json.WriteStartObject(name);
        json.WriteBoolean("on", on);
        json.WriteString("reason", reason);
        json.WriteEndObject();
    }

    private static void Moves(Utf8JsonWriter json, string name, int by, (bool Down, bool Up) further)
    {
        json.WriteStartObject(name);
        json.WriteNumber("by", by);
        json.WriteBoolean("down", further.Down);
        json.WriteBoolean("up", further.Up);
    }
}