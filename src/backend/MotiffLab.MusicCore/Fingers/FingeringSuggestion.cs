using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Fingers;

/// <summary>A strategy's fingering of both hands, and the strategies that came out the same and are not answered apart.</summary>
internal sealed record StrategyFingering(PianoStrategy Strategy, IReadOnlyList<PianoStrategy> Same, IReadOnlyList<HandFingering> Hands)
{
    /// <summary>Each note's finger, both hands.</summary>
    public IReadOnlyDictionary<string, int> Fingers { get; } = Hands.SelectMany(static hand => hand.Fingers).ToDictionary(static pair => pair.Key, static pair => pair.Value, StringComparer.Ordinal);

    /// <summary>Every rule the way paid, both hands, in time.</summary>
    public IReadOnlyList<FingerEvent> Events => [.. Hands.SelectMany(static hand => hand.Events).OrderBy(static paid => paid.At)];
}

/// <summary>
/// A suggested fingering of a passage (decision record 0039): for each strategy asked, both hands' fingers worked out as
/// one movement, a strategy that came out as another not answered apart; where the strategies answered differ; whether
/// the hands were inferred. Worked out each time it is asked for and never saved: the player keeps it as their own.
/// </summary>
/// <param name="Hands">The hand each note was fingered for.</param>
/// <param name="HandsInferred">Some note's hand was not imported or the player's: the app split the notes.</param>
/// <param name="Own">The notes the player gave a finger (their own fingering and the fingers given in the request), kept as they are.</param>
internal sealed partial record FingeringSuggestion(
    IReadOnlyList<StrategyFingering> Strategies,
    IReadOnlyDictionary<string, Hand> Hands,
    bool HandsInferred,
    HandSize Size,
    IReadOnlySet<string> Own)
{
    /// <summary>The notes the answered strategies give different fingers, in the order of the notes.</summary>
    public IReadOnlyList<string> Differ { get; } = [.. Strategies.SelectMany(static strategy => strategy.Fingers.Keys).Distinct(StringComparer.Ordinal)
        .Where(id => Strategies.Select(strategy => strategy.Fingers.GetValueOrDefault(id)).Distinct().Count() > 1)];

    /// <summary>Below middle C a note with no hand is the left hand's, as the score's staves split such notes.</summary>
    public const int MiddleC = 60;

    /// <summary>A part within this of middle C on both sides is one hand's.</summary>
    private const int OneStaff = 5;

    /// <summary>
    /// The fingering of <paramref name="notes"/> under each of <paramref name="strategies"/> (in their order), with the
    /// player's <paramref name="own"/> fingers fixed. A note's hand is its own; a note without one takes the hand its staff
    /// shows (below middle C the left, where the notes reach both clefs; else one hand, the right unless most are below), and
    /// the hands are then inferred. The <paramref name="tonic"/> (a pitch class), when known, keeps the thumb on the primary
    /// degrees (<see cref="FingerRule.StableThumb"/>). With <paramref name="only"/>, that hand's notes alone are fingered.
    /// </summary>
    public static FingeringSuggestion Of(IReadOnlyList<Note> notes, IReadOnlyDictionary<string, int> own, HandSize size, IReadOnlyList<Tick> phraseStarts, IReadOnlyList<PlaybackTempo> tempos, IReadOnlyList<PianoStrategy> strategies, int? tonic = null, Hand? only = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(strategies);
        bool split = notes.Any(static note => note.Pitch.MidiNumber < MiddleC - OneStaff) && notes.Any(static note => note.Pitch.MidiNumber > MiddleC + OneStaff);
        Hand whole = notes.Count(static note => note.Pitch.MidiNumber >= MiddleC) * 2 >= notes.Count ? Hand.Right : Hand.Left;
        Dictionary<string, Hand> hands = notes.ToDictionary(
            static note => note.Id,
            note => note.Hand?.Value ?? (!split ? whole : note.Pitch.MidiNumber >= MiddleC ? Hand.Right : Hand.Left),
            StringComparer.Ordinal);
        bool inferred = notes.Any(static note => note.Hand is not { } hand || hand.Attribution.Provenance is Provenance.Inferred or Provenance.Detected);
        var context = new FingeringContext(size, own, phraseStarts, tempos, tonic);
        var answered = new List<StrategyFingering>();
        foreach (PianoStrategy strategy in strategies)
        {
            HandFingering[] fingered = [.. new[] { Hand.Right, Hand.Left }
                .Where(hand => only is null || hand == only)
                .Select(hand => (Hand: hand, Notes: notes.Where(note => hands[note.Id] == hand).ToArray()))
                .Where(static hand => hand.Notes.Length > 0)
                .Select(hand => PianoFingering.Of(hand.Notes, hand.Hand, strategy, context))];
            var fingering = new StrategyFingering(strategy, [], fingered);
            int same = answered.FindIndex(other => other.Fingers.Count == fingering.Fingers.Count && other.Fingers.All(pair => fingering.Fingers.GetValueOrDefault(pair.Key) == pair.Value));
            if (same >= 0)
            {
                answered[same] = answered[same] with { Same = [.. answered[same].Same, strategy] };
            }
            else
            {
                answered.Add(fingering);
            }
        }

        return new FingeringSuggestion(answered, hands, inferred, size, own.Keys.ToHashSet(StringComparer.Ordinal));
    }

    /// <summary>
    /// How sure a note's finger is: the player's own is theirs (1); else 0.8 where every strategy answered gives it, 0.6
    /// where they differ, and at most 0.5 where its hand was inferred.
    /// </summary>
    public Attribution AttributionOf(Note note)
    {
        ArgumentNullException.ThrowIfNull(note);
        if (Own.Contains(note.Id))
        {
            return Attribution.UserEdited;
        }

        double sure = Differ.Contains(note.Id) ? 0.6 : 0.8;
        return Attribution.Inferred(note.Hand is { Attribution.Provenance: Provenance.Imported or Provenance.UserConfirmed or Provenance.UserEdited } ? sure : Math.Min(sure, 0.5));
    }
}