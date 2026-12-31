using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>«Сопровождение» of a draft (build 1.37, #1152; brief 4.10.6; canvas B-50 to B-52): the patterns a place can be given, and an accompaniment's chords in the answers of its tries.</summary>
internal static class DraftAccompanimentRequest
{
    private static readonly MusicalKey s_unstated = new(0, KeyMode.Major);

    /// <summary>
    /// The patterns for the place "place" (its first when none) of the draft "draft", nothing changed: "draft", "place";
    /// "reason", why none can be put there, in words, else null; "chords", one a bar as in <see cref="Write"/>; "styles", in the app's order, [{"style" (as
    /// drafts.try takes it), "title", "meter" [4, 4], "own" (it is the place's own meter, so the try can stand in the piece),
    /// "bar" {"length", "notes" [[onset, length, pitch]]} (a bar of it on a C major chord, for its picture)}]; "qualities", the kinds of chord a
    /// bar can be given, [{"quality" (as drafts.try takes it), "title", "suffix" (what its symbol has after the root)}].
    /// </summary>
    public static string Offers(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        SourceMusic written = place.BaseVariant.Music;
        IReadOnlyList<AccompanimentChord> chords = ChordsOf(owner, place);
        string? reason = chords.Any(static chord => chord.Root is not null) ? null : owner.Words.T(
            "The app names no chord here, so there is nothing to build an accompaniment on.",
            "Приложение не назвало здесь ни одного аккорда, строить сопровождение не на чем.");
        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", place.Id);
            json.WriteString("reason", reason);
            Chords(json, chords);
            OwnReadingAnswer.List(json, "styles", Enum.GetValues<AccompanimentStyle>(), style =>
            {
                TimeSignature? meter = Accompaniment.MeterOver(style, written.Bars);
                TimeSignature shown = meter ?? Usual(written);
                json.WriteString("style", JsonWrite.Name(style));
                json.WriteString("title", TryLabels.Style(style, owner.Words));
                JsonWrite.Numbers(json, "meter", [shown.Numerator, shown.Denominator]);
                json.WriteBoolean("own", meter is null);
                Bar(json, style, shown);
            });
            OwnReadingAnswer.List(json, "qualities", Enum.GetValues<ChordQuality>(), quality =>
            {
                ChordType type = new ChordLabel(0, quality).Type;
                json.WriteString("quality", JsonWrite.Name(quality));
                json.WriteString("title", ChordReference.Name(type, owner.Words));
                json.WriteString("suffix", ChordReference.Suffix(type));
            });
        });
    }

    /// <summary>The meter most of the place's bars are in.</summary>
    private static TimeSignature Usual(SourceMusic written) => written.Bars.GroupBy(static bar => bar.Signature).MaxBy(static bars => bars.Count())!.Key;

    private static void Bar(Utf8JsonWriter json, AccompanimentStyle style, TimeSignature meter)
    {
        var bar = new SourceMusic([], [new AssemblyBar(new TickSpan(Tick.Zero, meter.BarTicks), meter)], [new PlaybackTempo(Tick.Zero, PlaybackTempo.DefaultMicrosecondsPerQuarter)], []);
        SourceMusic drawn = Accompaniment.Of(bar, new TryAccompaniment(style, [new AccompanimentChord(new SpelledName(0, 0))]), Words.English);
        json.WriteStartObject("bar");
        json.WriteNumber("length", meter.BarTicks);
        json.WriteStartArray("notes");
        foreach (Note note in drawn.Notes)
        {
            json.WriteStartArray();
            json.WriteNumberValue(note.Span.Onset.Value);
            json.WriteNumberValue(note.Span.Duration);
            json.WriteNumberValue(note.Pitch.MidiNumber);
            json.WriteEndArray();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>
    /// "accompaniment" of a row: null for one that is none, else {"style", "chords": one a bar of the place, as they sound
    /// in the try, [{"state" (chord; silent; unnamed: the app is not sure of the bar's chord, which is silent), "symbol", and of a chord "step", "alter", "quality"}]}.
    /// </summary>
    public static void Write(Utf8JsonWriter json, TryRow row)
    {
        if (row.Recipe is not { Accompaniment: { } built } recipe)
        {
            json.WriteNull("accompaniment");
            return;
        }

        MusicalKey key = TryMusic.KeyOf(row.Music) ?? s_unstated;
        json.WriteStartObject("accompaniment");
        json.WriteString("style", JsonWrite.Name(built.Style));
        Chords(json, built.Chords.Select(chord => chord.Moved(recipe.Semitones, key)));
        json.WriteEndObject();
    }

    private static void Chords(Utf8JsonWriter json, IEnumerable<AccompanimentChord> chords) => OwnReadingAnswer.List(json, "chords", chords, chord =>
    {
        json.WriteString("state", chord.Root is not null ? "chord" : chord.Unnamed ? "unnamed" : "silent");
        json.WriteString("symbol", chord.Symbol);
        if (chord.Root is not null)
        {
            chord.WriteFields(json);
        }
    });

    /// <summary>A chord as drafts.try takes it: {"bar", "step", "alter", "quality"}, "bar" alone for silence.</summary>
    public static (int Bar, AccompanimentChord Chord) ChordSent(JsonElement sent)
    {
        using var chord = Request.Of(sent);
        if (!chord.Has("step"))
        {
            return (chord.RequiredInt("bar"), AccompanimentChord.Silence);
        }

        var root = new SpelledName(chord.RequiredInt("step"), chord.Int("alter") ?? 0);
        return root is { Step: >= 0 and <= 6, Alter: >= -1 and <= 1 } && chord.Enum<ChordQuality>("quality") is { } quality
            ? (chord.RequiredInt("bar"), new AccompanimentChord(root, quality))
            : throw FacadeException.BadRequest("A chord is sent as {\"bar\": 0, \"step\": 5, \"alter\": 0, \"quality\": \"minor\"}.");
    }

    /// <summary>The place's chords as the notes' screen shows them (<see cref="PlaceChords"/>).</summary>
    public static IReadOnlyList<AccompanimentChord> ChordsOf(OpenPiece owner, DraftPlace place)
    {
        TickSpan? inPiece = TryFit.InPiece(place.BaseVariant, SourceMusic.OfPiece(owner.Piece, owner.Notes), owner.Project.NotesId, owner.Words).Span;
        return PlaceChords.Of(place.BaseVariant.Music, inPiece, () => ChordRoundRequest.HarmonyOf(owner.State, owner.InKey(Request.Empty)), owner.Piece.Meter);
    }

    /// <summary>The key the place is written in, C major where it states none and none is read.</summary>
    public static MusicalKey KeyOf(DraftPlace place) => TryMusic.KeyOf(place.BaseVariant.Music) ?? s_unstated;
}