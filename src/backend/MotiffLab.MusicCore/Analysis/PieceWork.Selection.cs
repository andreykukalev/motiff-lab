using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// «Где трудно» (v1.16 plan item 2): the places of work of the selection by the strip's rules (<see cref="WorkPlaces"/>) and
/// its words, each named by its role in the form (<see cref="FormPlaces"/>) and what happens there, its bars after it. It
/// replaces the selection's hand jumps of 1.15 (<c>character.leaps</c>): the jumps are one of its kinds.
/// </summary>
public sealed partial record PieceWork
{
    /// <summary>The fact's id in the character lens.</summary>
    public const string FactId = "character.work";

    /// <summary>The places the fact names at most: the most kinds, then the most counted (as the strip numbers its main ones).</summary>
    public const int MostInSelection = 3;

    /// <summary>
    /// The selection's fact (lens Character): its places of work at the piece's usual tempo, at most
    /// <see cref="MostInSelection"/>, a place each; with none, the honest line that there is nothing of the kind there.
    /// Inferred where a place's hands are the app's guess.
    /// </summary>
    /// <param name="chosen">The selection's notes.</param>
    /// <param name="hands">Each note's hand as the whole piece's staves show it (<see cref="StaffHands.Of"/>).</param>
    /// <param name="form">The piece's sections, which name the places; empty, their bars name them.</param>
    /// <param name="figures">The hands' figures are named (<see cref="HandFigures"/>), so the line with no place says it is all made of them.</param>
    internal static MotifFact SelectionFact(IReadOnlyList<Note> chosen, IReadOnlyDictionary<string, Hand> hands, MeterMap meter, int tempoTenths, IReadOnlyList<DnaSection> form, bool figures, Words w)
    {
        ArgumentNullException.ThrowIfNull(form);
        WorkPlace[] places = [.. WorkPlaces.Of(chosen, meter, tempoTenths, hands)];
        string basis = w.T($"Counted: {Counted(w)}.", $"Считаем {Counted(w)}.");
        if (places.Length == 0)
        {
            string none = w.T("No fast runs, jumps or dense chords here", "Быстрых пробегов, прыжков и плотных аккордов здесь нет");
            return new MotifFact(FactId, FactLens.Character, FactCertainty.Detected, none + (figures ? w.T(": it is all made of the hands' figures.", ": всё складывается из рисунков рук.") : "."), basis);
        }

        WorkPlace[] shown = [.. places.OrderByDescending(static place => place.Kinds.Count).ThenByDescending(static place => place.Count).ThenBy(static place => place.Span.Onset)
            .Take(MostInSelection).OrderBy(static place => place.Span.Onset)];
        string[] labels = [.. shown.Select(place => FormPlaces.Name(form, place.Span, w) is { Length: > 0 } where ? $"{where}: {What(place, w)}" : Words.Capitalize(What(place, w)))];
        bool inferred = shown.Any(static place => place.Inferred);
        string more = places.Length > shown.Length ? " " + w.T($"And {w.Count(places.Length - shown.Length, "more smaller place", "more smaller places", "", "", "")}.", $"И ещё {w.Count(places.Length - shown.Length, "", "", "место", "места", "мест")} поменьше.") : "";
        return new MotifFact(
            FactId,
            FactLens.Character,
            inferred ? FactCertainty.Inferred : FactCertainty.Detected,
            string.Join("; ", labels) + "." + more,
            inferred ? $"{basis} {w.T("The hands were worked out by the app: check them.", "Руки определены приложением, проверьте.")}" : basis)
        {
            Places = [.. shown.Select((place, i) => new FactPlace(labels[i], place.Span, place.NoteIds) { Bars = w.Bars(place.FirstBar, place.LastBar) })],
        };
    }
}