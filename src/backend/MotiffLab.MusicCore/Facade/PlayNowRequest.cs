using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Сыграть сразу» on the facade (brief 4.7.9; canvas VP-14, B-113; <see cref="PlayNow"/>): what is offered of a place for
/// playback.now, and what sounds of it for playback's "of": "now". It reads the chords the chords' round sounds
/// (<see cref="ChordRoundRequest"/>), and changes neither the piece nor the selection.
/// </summary>
internal static class PlayNowRequest
{
    private static readonly (PlayNowBass Kind, string Name)[] s_basses = [(PlayNowBass.One, "one"), (PlayNowBass.Octave, "octave"), (PlayNowBass.Fifth, "fifth")];

    /// <summary>What sounds of the request's "span": the "bass" it names ("one", "octave" or "fifth"), or with none its chords, one a bar.</summary>
    public static IReadOnlyList<Note> Notes(SessionPiece state, KeyView view, Request request)
    {
        PlayNowBass? bass = null;
        if (request.Text("bass") is { } named)
        {
            int index = Array.FindIndex(s_basses, each => each.Name == named);
            bass = index >= 0 ? s_basses[index].Kind : throw FacadeException.BadRequest("\"bass\" is \"one\", \"octave\" or \"fifth\".");
        }

        return PlayNow.Notes(ChordRoundRequest.Bars(state, view, request), bass);
    }

    /// <summary>
    /// playback.now of "span" {onset, end}, or of the musician's own section that holds "at" where one does: {"place": {"onset",
    /// "end", "section" (whether it is their section), "name" (the section's, "" without one)}, "chords": [{"symbol", "name", "own" (the musician said it in a bar of the place)}] (the chords it is built
    /// on, the most held first), "basses": [{"kind", "mei" (its first bars, engraved alone)}] (none where fewer than half of
    /// the bars hold a chord read surely or a try stands in the place, no chords then either: only the melody is offered then), "melody": {"onset", "end", "first", "last"} (the place's beginning)}.
    /// </summary>
    public static string Answer(OpenPiece piece, KeyView view, Request request)
    {
        SessionPiece state = piece.State;
        MeterMap meter = state.Piece.Meter;
        TickSpan span = ChordRoundRequest.Span(request);
        (OwnSection? section, TickSpan place) = Place(request, span, state, meter);
        Words words = request.Text("language") is { } language ? Words.For(language) : state.Words;
        PieceDna harmony = ChordRoundRequest.HarmonyOf(state, view);
        IReadOnlyList<ChordRoundBar> bars = ChordRound.Of(harmony, meter, place, words);
        // Read from what is written, they do not go with a try that sounds in its place (<see cref="TriesView"/>).
        bool tried = TriesView.Standing(piece).Any(standing => standing.Span.Overlaps(place));
        bool clear = !tried && MainChords.AreClear(harmony, bars[0].Bar, bars[^1].Bar) && bars.Any(static bar => bar.State == ChordRoundState.Sounds);
        TickSpan melody = PlayNow.Beginning(bars);
        return Facade.Answer.Write(json =>
        {
            json.WriteStartObject("place");
            json.WriteNumber("onset", place.Onset.Value);
            json.WriteNumber("end", place.End.Value);
            json.WriteBoolean("section", section is not null);
            json.WriteString("name", section?.Name ?? "");
            json.WriteEndObject();

            json.WriteStartArray("chords");
            foreach (MainChord chord in clear ? MainChords.Of(harmony, bars[0].Bar, bars[^1].Bar) : [])
            {
                json.WriteStartObject();
                json.WriteString("symbol", chord.Symbol);
                json.WriteString("name", bars.First(bar => bar.Bar == chord.FirstBar).Name);
                json.WriteBoolean("own", bars.Any(bar => bar.Own && chord.Bars.Contains(bar.Bar)));
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteStartArray("basses");
            foreach ((PlayNowBass kind, string name) in clear ? s_basses : [])
            {
                json.WriteStartObject();
                json.WriteString("kind", name);
                json.WriteString("mei", Picture(PlayNow.Notes(bars, kind), PlayNow.Pictured(bars)!.Value, state, view));
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteStartObject("melody");
            json.WriteNumber("onset", melody.Onset.Value);
            json.WriteNumber("end", melody.End.Value);
            json.WriteNumber("first", bars[0].Bar);
            json.WriteNumber("last", bars[Math.Min(PlayNow.FirstBars, bars.Count) - 1].Bar);
            json.WriteEndObject();
        });
    }

    /// <summary>The bass over its first bars in the key shown: all under middle C and of no hand, it stands on one bass staff.</summary>
    private static string Picture(IReadOnlyList<Note> bass, (int First, int Last) bars, SessionPiece state, KeyView view) =>
        NotationGenerator.Generate(bass, state.Piece.Meter, view.Written, state.Piece.End, bars: new BarRange(bars.First, bars.Last)).Mei;

    /// <summary>The musician's section that holds the request's "at", else the <paramref name="span"/> asked, which also goes for an "at" past what is played of a long section.</summary>
    private static (OwnSection? Section, TickSpan Place) Place(Request request, TickSpan span, SessionPiece state, MeterMap meter)
    {
        if (request.Long("at") is { } at && state.Project.OwnReading.SectionAt(new Tick(Math.Max(at, 0))) is { } section
            && Held(section.Span, meter) is var held && held.End.Value > at)
        {
            return (section, held);
        }

        return (null, Held(span, meter));
    }

    /// <summary>A place longer than a selection may be, its first bars, as the line with the cursor is offered.</summary>
    private static TickSpan Held(TickSpan place, MeterMap meter)
    {
        Bar last = meter.GetBar(meter.BarAt(place.Onset).Number + MotifSelection.MaxBars - 1);
        return place.End > last.Span.End ? TickSpan.FromBounds(place.Onset, last.Span.End) : place;
    }
}