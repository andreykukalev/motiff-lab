using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>Where a place lies in its draft's score: its ticks and the draft's own bar numbers, both ends included.</summary>
/// <param name="Key">The key its result has at its start, as its source states it; null when its source states none.</param>
internal sealed record DraftPlaceSpan(string Place, TickSpan Span, int FirstBar, int LastBar, KeySignature? Key);

/// <summary>
/// A draft as one score (decision record 0034, section 2): the places' results in order, each in its own meter, key and
/// tempo, nothing fitted to the place before or after it, the bars numbered from 1 through them. Each place starts with
/// its own tempo: the one its result has at its start, else the tempo a piece with none plays at (marked
/// <see cref="TempoSource.Default"/>). It starts with the key its result has at its start; a place with none states no key
/// (<see cref="DraftPlaceSpan.Key"/> null), and only where an earlier place's key would run on into it does the score
/// cancel that key, with no sharps or flats and no mode, so no key is shown as one its source states.
/// </summary>
internal sealed record DraftMusic(SourceMusic Music, IReadOnlyList<DraftPlaceSpan> Places)
{
    /// <summary>
    /// How the notes of places moved to another key are written (version 1.10): as the notes they were, by the interval's
    /// letters (<see cref="Transposition.Spelling"/>), so a draft in C minor writes Für Elise's D♯ as F♯; notes heard with no
    /// key stated in the key worked out for the draft's notes, the one its page writes (<see cref="Transposition.WrittenIn"/>);
    /// null when no place moved.
    /// </summary>
    public TransposedSpelling? Spelling { get; private init; }

    /// <summary>The draft's <see cref="Spelling"/>, its places rebuilt only when a step of its journal moves one to another key.</summary>
    public static TransposedSpelling? SpellingOf(Draft draft) => draft.Steps.Any(static step => step is DraftTranspose) ? Of(draft).Spelling : null;

    /// <summary>
    /// The music of the variant <paramref name="variant"/> alone, or, with <see cref="TryRecipe.Result"/> for it, what the steps
    /// made of the place <paramref name="place"/>.
    /// </summary>
    /// <exception cref="KeyNotFoundException">The draft has no such variant or place.</exception>
    public static SourceMusic OfRow(Draft draft, string variant, string? place) => variant == TryRecipe.Result
        ? draft.ResultOf((draft.Places.FirstOrDefault(each => each.Id == place) ?? throw new KeyNotFoundException($"The draft has no place {place}.")).Id).Music
        : (draft.Variants.FirstOrDefault(each => each.Id == variant) ?? throw new KeyNotFoundException($"The draft has no variant {variant}.")).Music;

    public static DraftMusic Of(Draft draft)
    {
        ArgumentNullException.ThrowIfNull(draft);
        PlaceResult[] results = [.. draft.Places.Select(place => draft.ResultOf(place.Id))];
        SourceMusic music = Joined([.. results.Select(static result => result.Music)]);
        List<(string Place, TickSpan Span, int FirstIndex, KeySignature? Key)> spans = [];
        List<(Tick At, int Original, int Written, int Semitones)> spelled = [];
        long offset = 0;
        int firstIndex = 0;
        foreach ((DraftPlace place, PlaceResult placed) in draft.Places.Zip(results))
        {
            SourceMusic result = placed.Music;
            spelled.AddRange(placed.Spelled.Select(section => section with { At = section.At.Offset(offset) }));
            spans.Add((place.Id, new TickSpan(new Tick(offset), Length(result)), firstIndex, KeyAtStart(result)));
            firstIndex += result.Bars.Count;
            offset += Length(result);
        }

        return new DraftMusic(music, [.. spans.Select((span, index) => new DraftPlaceSpan(
            span.Place,
            span.Span,
            music.NumberOf(span.FirstIndex),
            music.NumberOf((index + 1 < spans.Count ? spans[index + 1].FirstIndex : music.Bars.Count) - 1),
            span.Key))])
        {
            Spelling = spelled.Any(static section => section.Semitones != 0)
                ? Transposition.Spelling(Transposition.WrittenIn(spelled, MusicalKey.WorkedOut(Transcribed.AreHeard(music.Notes), music.Keys, music.Notes)))
                : null,
        };
    }

    /// <summary>
    /// The pieces of music one after another as one, each starting with its own tempo and key, as the type says of places.
    /// </summary>
    public static SourceMusic Joined(IReadOnlyList<SourceMusic> parts)
    {
        ArgumentNullException.ThrowIfNull(parts);
        List<Note> notes = [];
        List<AssemblyBar> bars = [];
        List<PlaybackTempo> tempos = [];
        List<KeySignature> keys = [];
        long offset = 0;
        foreach (SourceMusic part in parts)
        {
            Tick start = new(offset);
            notes.AddRange(part.Notes.Select(note => note with { Span = new TickSpan(note.Span.Onset.Offset(offset), note.Span.Duration) }));
            bars.AddRange(AssemblyBars.Moved(part.Bars, offset));
            if (!part.Tempos.Any(static tempo => tempo.At == Tick.Zero))
            {
                tempos.Add(new PlaybackTempo(start, PlaybackTempo.PieceDefaultMicrosecondsPerQuarter, TempoSource.Default));
            }

            tempos.AddRange(part.Tempos.Select(tempo => tempo with { At = tempo.At.Offset(offset) }));
            if (KeyAtStart(part) is null && keys.Count > 0)
            {
                keys.Add(new KeySignature(start, 0, null));
            }

            keys.AddRange(part.Keys.Select(key => key with { At = key.At.Offset(offset) }));
            offset += Length(part);
        }

        return new SourceMusic(notes, bars, tempos, keys);
    }

    /// <summary>How long a part of the score lasts, never nothing.</summary>
    private static long Length(SourceMusic music) => Math.Max(1, music.End.Value);

    private static KeySignature? KeyAtStart(SourceMusic music) => music.Keys.FirstOrDefault(static key => key.At == Tick.Zero);
}