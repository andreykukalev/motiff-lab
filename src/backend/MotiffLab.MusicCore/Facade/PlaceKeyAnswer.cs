using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>structure.key: the keys a place is in, as the harmony lane holds them (card «Тональность» of «Гармония и строение», canvas B-03).</summary>
internal static class PlaceKeyAnswer
{
    /// <summary>
    /// {"keys": each key that sounds in the place, in order, with the part of the place it holds (<see cref="OwnReadingAnswer.Place"/>),
    /// "fifths", "mode", "state" ("notes", "own", the musician's, or "guess") and "text" («Ля минор. Дом здесь нота A.», a guess
    /// «Похоже, ля минор. …»); empty where no key is known}.
    /// </summary>
    public static string Write(SessionPiece state, KeyView view, TickSpan place) => Answer.Write(json =>
        OwnReadingAnswer.List(json, "keys", ChordRoundRequest.HarmonyOf(state, view).Keys.Where(key => key.Span.Overlaps(place)), key =>
        {
            bool guess = !key.Own && key.Inferred;
            Words words = state.Words;
            OwnReadingAnswer.Place(json, TickSpan.FromBounds(new Tick(Math.Max(key.Span.Onset.Value, place.Onset.Value)), new Tick(Math.Min(key.Span.End.Value, place.End.Value))), state);
            json.WriteNumber("fifths", key.Key.Fifths);
            json.WriteString("mode", JsonWrite.Name(key.Key.Mode));
            json.WriteString("state", key.Own ? "own" : guess ? "guess" : "notes");
            string name = key.Key.NameIn(words);
            json.WriteString("text", words.Say(
                "facade.structure.home",
                ("key", Words.Capitalize(guess ? words.Say("facade.structure.seems", ("moved", name)) : name)),
                ("tonic", key.Key.Spell(60 + key.Key.TonicPitchClass, words))));
        }));
}
