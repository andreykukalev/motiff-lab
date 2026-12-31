using System.Text.Json;

using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The hints to a stretch of a recording on the facade (brief 4.13.11; <see cref="RecordingHints"/>), on piece 0: the notes the iPad heard
/// come with the request, for no piece keeps them, and nothing is saved.
/// </summary>
internal static class RecordingHintsRequest
{
    /// <summary>The numbers of a note in "notes": its key, start, end and velocity.</summary>
    private const int Fields = 4;

    public static readonly FacadeCall<MusicCoreFacade>[] Calls = [new("recording.hints", static (_, request) => Of(request))];

    /// <summary>
    /// "startMs" and "endMs" of the stretch; "notes", four numbers a note (key, start and end in ms, velocity); "moved"? the semitones the
    /// sound is moved by; "names"? [{"startMs", "endMs", "name"}], what the musician named in the recording; "home"? the one they chose of
    /// two, a choice's "home"; both are of the recording's own pitch and move with the sound; "language" and "naming"? Answers {"names" (the twelve pitch classes as the hints write them), "region": {"text", "why",
    /// "low", "high", "doubtful"}, "first": {"text", "why", "keys"}, "home": {"text", "why", "classes", "home" (a pitch class, null while
    /// unclear), "choices": [{"home" (what the request takes), "name", "chosen"}]}, "bass": {"text", "why", "places": [{"startMs", "key", "name", "chord" (its words),
    /// "keys"}]}}; a hint with nothing to say is null.
    /// </summary>
    private static string Of(Request request)
    {
        long start = Moment(request, "startMs");
        long end = Moment(request, "endMs");
        IReadOnlyList<int> numbers = request.Ints("notes");
        if (end <= start || numbers.Count % Fields != 0)
        {
            throw FacadeException.BadRequest($"\"endMs\" lies after \"startMs\", and \"notes\" has {Fields} numbers a note.");
        }

        if (request.Int("home") is < 0 or > 11)
        {
            throw FacadeException.BadRequest("\"home\" is a pitch class, 0 to 11.");
        }

        int moved = request.Int("moved") ?? 0;
        IEnumerable<HeardKey> notes = numbers.Chunk(Fields).Select(note => new HeardKey(note[0] + moved, note[1], note[2], note[3]));
        OwnSoundName[] names = [.. request.Elements("names").Select(Request.Of)
            .Select(static named => OwnSoundName.Read(Moment(named, "startMs"), Moment(named, "endMs"), named.Required("name"))).OfType<OwnSoundName>()
            .Select(name => name with { PitchClass = Class(name.PitchClass + moved) })];
        var words = Words.For(request.Text("language"), request.Text("naming"));
        var hints = RecordingHints.Of(notes, start, end, names, request.Int("home") is { } home ? Class(home + moved) : null, moved);
        return Answer.Write(json =>
        {
            Texts(json, "names", hints.NamesIn(words));
            Hint(json, "region", hints.RegionIn(words), () =>
            {
                json.WriteNumber("low", hints.Region!.Low);
                json.WriteNumber("high", hints.Region.High);
                Answer.OptionalNumber(json, "doubtful", hints.Region.Doubtful);
            });
            Hint(json, "first", hints.FirstIn(words), () => Numbers(json, "keys", hints.First));
            Hint(json, "home", hints.HomeIn(words), () => Home(json, hints, moved, words));
            Hint(json, "bass", hints.BassIn(words), () => Places(json, hints, words));
        });
    }

    private static int Class(int key) => ((key % 12) + 12) % 12;

    private static long Moment(Request request, string name) => request.Long(name) ?? throw FacadeException.BadRequest($"The request needs \"{name}\", in milliseconds.");

    private static void Hint(Utf8JsonWriter json, string name, HintWords? words, Action more)
    {
        if (words is not { } said)
        {
            json.WriteNull(name);
            return;
        }

        json.WriteStartObject(name);
        json.WriteString("text", said.Text);
        json.WriteString("why", said.Why);
        more();
        json.WriteEndObject();
    }

    private static void Home(Utf8JsonWriter json, RecordingHints hints, int moved, Words words)
    {
        HintHome home = hints.Home!;
        Numbers(json, "classes", home.Classes);
        Answer.OptionalNumber(json, "home", hints.Tonic);
        json.WriteStartArray("choices");
        foreach (MusicalKey rival in home.Rivals)
        {
            json.WriteStartObject();
            json.WriteNumber("home", Class(rival.TonicPitchClass - moved));
            json.WriteString("name", rival.Spell(60 + rival.TonicPitchClass, words));
            json.WriteBoolean("chosen", home.Own && hints.Tonic == rival.TonicPitchClass);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void Places(Utf8JsonWriter json, RecordingHints hints, Words words)
    {
        json.WriteStartArray("places");
        foreach (HintBass bass in hints.Basses!.Places)
        {
            json.WriteStartObject();
            json.WriteNumber("startMs", bass.StartMs);
            json.WriteNumber("key", bass.Key);
            json.WriteString("name", hints.Spelling.Spell(bass.Key, words));
            json.WriteString("chord", hints.ChordIn(bass, words));
            Numbers(json, "keys", bass.ChordKeys);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void Texts(Utf8JsonWriter json, string name, IReadOnlyList<string> texts)
    {
        json.WriteStartArray(name);
        foreach (string text in texts)
        {
            json.WriteStringValue(text);
        }

        json.WriteEndArray();
    }

    private static void Numbers(Utf8JsonWriter json, string name, IReadOnlyList<int> numbers)
    {
        json.WriteStartArray(name);
        foreach (int number in numbers)
        {
            json.WriteNumberValue(number);
        }

        json.WriteEndArray();
    }
}