using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The musician's own chords, keys and sections of the open piece (brief 4.6.4, 4.7.17, rule 19; decision record 0046): the
/// project keeps them (<see cref="Projects.Project.OwnReading"/>) and only the musician changes them. Each call takes
/// "semitones" as the calls that show the piece do: chords and keys are then named and answered in the key shown, and
/// kept in the piece's own. An edit never changes the selection or the app's own reading.
/// </summary>
internal static class OwnReadingRequest
{
    public static readonly FacadeCall<OpenPiece>[] Calls =
    [
        new("ownReading", static (piece, request) => Answer.Write(json => OwnReadingAnswer.Write(json, piece.State, piece.InKey(request))), CallFlags.OpenFirst),
        new("ownReading.chord", static (piece, request) => ChordAt(piece.State, piece.InKey(request), request)),
        new("ownReading.edit", static (piece, request) => Edit(piece, request)),
    ];

    /// <summary>
    /// ownReading.edit: one change, one step for Undo; one of
    /// "chord" {"places": [{onset, end}], "step", "alter", "type"} with "now": the chord set on each place at once, "step" 0
    /// (C) to 6 (B), "alter" −1 to 1, "type" one of the chords the app names in a piece;
    /// "clearChord" {onset, end}: the musician's chord off the place, the app's reading there again;
    /// "key" {"from" (a tick; left out, the whole piece, in the place of every key named), "fifths", "mode"};
    /// "clearKey" {"from"} (left out, every key named);
    /// "section" {"onset", "end", "name", "was"}: a section marked; with "was", the tick a section starts at, that section
    /// moved or renamed (its name stays when "name" is not sent, and a null or blank one takes it away);
    /// "removeSection" (the tick it starts at);
    /// "restore" (a "state" or "previous" an answer gave) with "expected" (the "state" the step being undone or redone
    /// left; refused <c>unavailable</c> when the reading has changed since).
    /// The answer is ownReading's with "gaveWay" (<see cref="OwnReadingAnswer.GaveWay"/>) and "previous", the state before.
    /// </summary>
    private static string Edit(OpenPiece piece, Request request)
    {
        OwnReading before = piece.Project.OwnReading;
        KeyView view = piece.InKey(request);
        (OwnReading after, IReadOnlyList<GivenWay> gaveWay) = Edited(before, request, view, piece.Piece.End, piece.Words);
        piece.Keep(piece.Project with { OwnReading = after });
        piece.Selection.ForgetUnderstanding();
        return Answer.Write(json =>
        {
            OwnReadingAnswer.Write(json, piece.State, view);
            OwnReadingAnswer.GaveWay(json, piece.State, gaveWay, view);
            OwnReadingAnswer.State(json, "previous", before);
        });
    }

    private static (OwnReading After, IReadOnlyList<GivenWay> GaveWay) Edited(OwnReading own, Request request, KeyView view, Tick end, Words words)
    {
        if (request.Has("chord"))
        {
            Request chord = request.Object("chord");
            TickSpan[] places = [.. chord.Elements("places").Select(place => Within(Fields(place), end))];
            OwnChord[] set = places.Length > 0 ? [.. places.Select(place => view.Back(ChordIn(chord, place, request.Now())))] : throw FacadeException.BadRequest("\"chord\" needs \"places\", each {onset, end}.");
            return (set.Aggregate(own, static (reading, each) => reading.WithChord(each)), GivenWay.Under(own.Chords.Where(chord => !places.Contains(chord.Span)), places));
        }

        if (request.Has("section"))
        {
            return Section(own, request.Object("section"), end);
        }

        OwnReading after = request.Has("clearChord") ? own.WithoutChords(Within(request.Object("clearChord"), end))
            : request.Has("key") ? Key(own, request.Object("key"), view.Semitones, end)
            : request.Has("clearKey") ? own.WithoutKey(request.Object("clearKey").Long("from") is long from ? KeyNamedAt(own, from).From : null)
            : request.Long("removeSection") is long at ? own.WithoutSection(SectionFrom(own, at))
            : request.Has("restore") ? Restored(own, request, words)
            : throw FacadeException.BadRequest("Send \"chord\", \"clearChord\", \"key\", \"clearKey\", \"section\", \"removeSection\", or \"restore\" (a state) with \"expected\".");
        return (after, []);
    }

    private static (OwnReading After, IReadOnlyList<GivenWay> GaveWay) Section(OwnReading own, Request section, Tick end)
    {
        OwnSection? was = section.Long("was") is long start ? SectionFrom(own, start) : null;
        var marked = new OwnSection(Within(section, end), section.Sends("name") ? section.Text("name") : was?.Name);
        // One only renamed is still the one set on its own Notes.
        marked = marked.Span == was?.Span ? marked with { Home = was.Home } : marked;
        OwnReading others = was is null ? own : own.WithoutSection(was);
        return (others.WithSection(marked), GivenWay.Under(others.Sections, [marked.Span]));
    }

    private static OwnReading Key(OwnReading own, Request key, int semitones, Tick end)
    {
        MusicalKey named = new OwnKey(Tick.Zero, KeyIn(key)).Moved(-semitones).Key;
        return key.Long("from") is not long from ? own.InKey(named)
            : from >= 0 && from < end.Value ? own.WithKey(new OwnKey(new Tick(from), named))
            : throw FacadeException.BadRequest("A key is named from a tick within the piece.");
    }

    private static OwnKey KeyNamedAt(OwnReading own, long from) =>
        own.Keys.FirstOrDefault(key => key.From.Value == from) ?? throw FacadeException.BadRequest($"No key is named at {from}.");

    private static OwnSection SectionFrom(OwnReading own, long onset) =>
        own.Sections.FirstOrDefault(section => section.Span.Onset.Value == onset) ?? throw FacadeException.BadRequest($"No section starts at {onset}.");

    /// <summary>The reading "restore" puts back, once the piece's is the one "expected"; otherwise, changed since, refused.</summary>
    private static OwnReading Restored(OwnReading own, Request request, Words words)
    {
        if (!request.Has("expected"))
        {
            throw FacadeException.BadRequest("\"restore\" needs \"expected\", the reading the step being undone or redone left (its answer's \"state\").");
        }

        return StateOf(request.Object("expected")).Equals(own)
            ? StateOf(request.Object("restore"))
            : throw FacadeException.Unavailable(words.T(
                "Your chords, key or sections have changed since, so this step can no longer be undone.",
                "Ваши аккорды, тональность или разделы с тех пор изменились, этот шаг уже не отменить."));
    }

    /// <summary>The reading a state holds, as <see cref="OwnReadingAnswer.State"/> writes it.</summary>
    private static OwnReading StateOf(Request state) => OwnReading.Of(
        state.Elements("chords").Select(static element => KeptChord(Fields(element))),
        state.Elements("keys").Select(static element => KeptKey(Fields(element))),
        state.Elements("sections").Select(static element => KeptSection(Fields(element)))) with
    {
        Waiting = [.. state.Elements("waiting").Select(static element => Waiting(Fields(element)))],
    };

    private static OwnChord KeptChord(Request chord) =>
        ChordIn(chord, SpanIn(chord), DateTimeOffset.TryParse(chord.Text("at"), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTimeOffset at) ? at : throw FacadeException.BadRequest("A chord kept has \"at\", when it was set.")) with { Home = HomeOf(chord) };

    private static OwnKey KeptKey(Request key) =>
        key.Long("from") is long from and >= 0 ? new OwnKey(new Tick(from), KeyIn(key)) { Home = HomeOf(key) } : throw FacadeException.BadRequest("A key kept has \"from\", a tick.");

    private static OwnSection KeptSection(Request section) => new(SpanIn(section), section.Text("name")) { Home = HomeOf(section) };

    private static OwnHome? HomeOf(Request word) => word.Has("home") ? new OwnHome(word.Object("home").Required("notes"), SpanIn(word.Object("home"))) : null;

    private static IOwnWord Waiting(Request word)
    {
        IOwnWord kept = word.Text("kind") switch
        {
            "chord" => KeptChord(word),
            "key" => KeptKey(word),
            "section" => KeptSection(word),
            _ => throw FacadeException.BadRequest("What waits is of the \"kind\" \"chord\", \"key\" or \"section\"."),
        };
        return kept.Home is null ? throw FacadeException.BadRequest("What waits has \"home\", where it was set.") : kept;
    }

    /// <summary>
    /// ownReading.chord: what the sheet of a chord shows for "place" {onset, end}: {"notes": [{"pitchClass", "name"}] that sound
    /// there, from the lowest up; "app": the chord the app reads there ("E"), or null when it names none; "own": the
    /// musician's chord on the place (the first, where it holds several), or null; "same": the other places with exactly these notes (<see cref="SameNotes"/>),
    /// each {onset, end, firstBar, lastBar, "app", "own" (the symbol of theirs there, or null)}, but those whose chord, theirs
    /// or else the app's, is this one already: an offer, which changes nothing
    /// until "chord" is sent with the places the musician tapped}.
    /// </summary>
    private static string ChordAt(SessionPiece state, KeyView view, Request request)
    {
        int semitones = view.Semitones;
        TickSpan place = Within(request.Object("place"), state.Piece.End);
        OwnReading own = state.Project.OwnReading;
        PieceDna harmony = state.Doubt().On(PieceDna.HarmonyOf(state.Notes, state.Piece.Meter, state.Piece.Keys, state.Piece.End, []));
        OwnChord? chord = OwnAt(place);
        TickSpan[] same = [.. SameNotes.Elsewhere(state.Notes, state.Piece.Meter, place, state.Piece.End)
            .Where(other => chord is null || Said(other) != chord.Chord)];
        int fifths = Transposition.Moved((own.KeyAt(place.Onset)?.Key ?? harmony.Keys.LastOrDefault(key => key.Span.Onset <= place.Onset)?.Key ?? MusicalKey.CMajor).Fifths, semitones);
        return Answer.Write(json =>
        {
            json.WriteStartArray("notes");
            foreach (int pitchClass in SameNotes.Sounding(state.Notes, place).Select(pitchClass => (pitchClass + semitones + 12) % 12))
            {
                json.WriteStartObject();
                json.WriteNumber("pitchClass", pitchClass);
                json.WriteString("name", new MusicalKey(fifths, KeyMode.Major).SpellClass(pitchClass));
                json.WriteEndObject();
            }

            json.WriteEndArray();
            App(json, harmony, place);
            if (chord is null)
            {
                json.WriteNull("own");
            }
            else
            {
                json.WriteStartObject("own");
                OwnReadingAnswer.Place(json, chord.Span, state.Piece.Meter);
                OwnReadingAnswer.Chord(json, view.Moved(chord), state.Words);
                json.WriteEndObject();
            }

            json.WriteStartArray("same");
            foreach (TickSpan other in same)
            {
                json.WriteStartObject();
                OwnReadingAnswer.Place(json, other, state.Piece.Meter);
                App(json, harmony, other);
                json.WriteString("own", OwnAt(other) is { } theirs ? view.Moved(theirs).Symbol : null);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });

        OwnChord? OwnAt(TickSpan at) => own.Chords.FirstOrDefault(each => each.Span.Overlaps(at));

        // The musician's word on a place comes before the app's.
        ChordLabel? Said(TickSpan at) => OwnAt(at) is { } theirs ? theirs.Chord : AppChord(harmony, state.Piece.Meter, at)?.Chord;

        void App(Utf8JsonWriter json, PieceDna read, TickSpan at) => json.WriteString("app", AppChord(read, state.Piece.Meter, at) is { } named
            ? $"{new MusicalKey(Transposition.Moved(named.Key.Fifths, semitones), named.Key.Mode).SpellClass(named.Chord.Root + semitones)}{ChordReference.Suffix(named.Chord.Type)}"
            : null);
    }

    /// <summary>The chord the app names in the bars of <paramref name="place"/>; null when it names none there, or not the same in each.</summary>
    private static DnaChord? AppChord(PieceDna harmony, MeterMap meter, TickSpan place)
    {
        int first = meter.BarAt(place.Onset).Number;
        int last = meter.BarAt(new Tick(place.End.Value - 1)).Number;
        DnaChord[] bars = [.. harmony.Harmony.Where(chord => chord.Bar >= first && chord.Bar <= last)];
        return bars.Length == last - first + 1 && bars.All(chord => chord.Clear && chord.Chord == bars[0].Chord) ? bars[0] : null;
    }

    private static Request Fields(JsonElement element) =>
        element.ValueKind == JsonValueKind.Object ? Request.Of(element) : throw FacadeException.BadRequest("A list of places, chords, keys or sections holds objects.");

    private static OwnChord ChordIn(Request chord, TickSpan place, DateTimeOffset at)
    {
        ChordQuality? quality = Enum.GetValues<ChordQuality>().Cast<ChordQuality?>().FirstOrDefault(each => ChordReference.Id(new ChordLabel(0, each!.Value).Type) == chord.Text("type"));
        return chord.RequiredInt("step") is var step and >= 0 and <= 6 && (chord.Int("alter") ?? 0) is var alter and >= -1 and <= 1 && quality is { } kind
            ? new OwnChord(place, new SpelledName(step, alter), kind, at)
            : throw FacadeException.BadRequest("A chord is \"step\" 0 to 6, \"alter\" −1 to 1 and \"type\", a chord the app names in a piece (\"major\", \"minor7\").");
    }

    private static MusicalKey KeyIn(Request key) =>
        key.Int("fifths") is int fifths and >= -7 and <= 7 && key.Enum<KeyMode>("mode") is { } mode
            ? new MusicalKey(fifths, mode)
            : throw FacadeException.BadRequest("A key is \"fifths\" −7 to 7 and \"mode\", \"major\" or \"minor\".");

    private static TickSpan SpanIn(Request place) =>
        place.Long("onset") is long onset and >= 0 && place.Long("end") is long end && end > onset
            ? TickSpan.FromBounds(new Tick(onset), new Tick(end))
            : throw FacadeException.BadRequest("A place is {onset, end} in ticks, its end after its start.");

    private static TickSpan Within(Request place, Tick end) =>
        SpanIn(place) is var span && span.End <= end ? span : throw FacadeException.BadRequest("The place lies within the piece.");
}