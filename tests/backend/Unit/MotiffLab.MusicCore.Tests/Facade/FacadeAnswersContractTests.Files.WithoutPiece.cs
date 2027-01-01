using System.Text.Encodings.Web;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The answers files of the calls that need no open piece (<see cref="FacadeAnswersContractTests"/>): the reference cards and the library.</summary>
public partial class FacadeAnswersContractTests
{
    /// <summary>The calls and requests each of these files keeps, in its order.</summary>
    private static readonly Dictionary<string, (string Call, string? Request)[]> s_filesWithoutPiece = new()
    {
        // The reference cards with no piece open: keys, a scale, a chord, the settings' state and the harmony explorer.
        ["reference"] =
        [
            ("reference.key", """{"fifths":-3}"""),
            ("reference.scale", """{"fifths":2,"mode":"minor"}"""),
            ("reference.chord", """{"root":2,"quality":"minor"}"""),
            ("settings.state", null),
            ("reference.explorer", """{"fifths":0,"mode":"major","language":"en"}"""),
        ],
        // A folder planned for the library (version 0.4): a score with its title and composer, two PDFs with the same bytes
        // (one a duplicate), and a file it cannot take.
        ["library"] =
        [
            ("library.plan", """{"files":[{"path":"Бах/Prelude.musicxml","bytes":500,"musicXml":"PD94bWwgdmVyc2lvbj0iMS4wIj8+PHNjb3JlLXBhcnR3aXNlIHZlcnNpb249IjQuMCI+PHdvcms+PHdvcmstdGl0bGU+UHJlbHVkZSBpbiBDPC93b3JrLXRpdGxlPjwvd29yaz48aWRlbnRpZmljYXRpb24+PGNyZWF0b3IgdHlwZT0iY29tcG9zZXIiPkouIFMuIEJhY2g8L2NyZWF0b3I+PC9pZGVudGlmaWNhdGlvbj48cGFydC1saXN0Lz48L3Njb3JlLXBhcnR3aXNlPg=="},{"path":"Шопен/Chopin - Ballade No. 1.pdf","bytes":1000,"sha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","pages":24},{"path":"Концерт/Ballade.pdf","bytes":1000,"sha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"},{"path":"readme.txt","bytes":3}],"library":[],"folders":"playlists"}"""),
        ],
        // The library's playlists (version 1.7, on piece 0): moved from the pieces' properties, read, a playlist made, a name
        // taken, a piece moved and two copies resolved; "<playlists>" is a playlists file with "Бах" holding two pieces.
        ["playlists"] =
        [
            ("playlists.migrate", """{"pieces":[{"id":"p_answers","playlists":["Бах","Für Elise"]},{"id":"p_other","playlists":["бах"]}]}"""),
            ("playlists", """{"file":"<playlists>"}"""),
            ("playlists.create", """{"file":"<playlists>","name":"Для рояля","pieces":["p_answers"]}"""),
            ("playlists.create", """{"file":"<playlists>","name":"БАХ"}"""),
            ("playlists.move", """{"file":"<playlists>","id":"list_0001","pieces":["p_other"],"before":"p_answers"}"""),
            ("playlists.resolve", """{"here":"<playlists>","savedHere":"2026-11-28T10:05:00Z","online":"<playlists>","savedOnline":"2026-11-28T10:00:00Z"}"""),
        ],
        // The stack of two iPads made one (0054, on piece 0): the other's removal and this one's new piece both count.
        ["stack"] =
        [
            ("stack.resolve", """{"here":{"pieces":[{"id":"p_a","at":"2027-01-02T10:00:00.000Z"},{"id":"p_b","at":"2027-01-02T10:00:00.000Z"},{"id":"p_c","at":"2027-01-02T10:05:00.000Z"}],"removed":[],"playlist":"list_0001","linked":"2027-01-02T10:00:00.000Z"},"online":"{\"format\":\"motiff-lab-stack\",\"version\":1,\"minReader\":1,\"pieces\":[{\"id\":\"p_b\",\"at\":\"2027-01-02T10:00:00.000Z\"}],\"removed\":[{\"id\":\"p_a\",\"at\":\"2027-01-02T10:04:00.000Z\"}],\"playlist\":\"list_0001\",\"linked\":\"2027-01-02T10:00:00.000Z\"}","known":true,"now":"2027-01-02T10:06:00Z"}"""),
        ],
        // The musician's own observations (brief 4.14.9, on piece 0): one written, two read, one changed, deleted and put
        // back; "<observations>" is their file with two of them.
        ["observations"] =
        [
            ("observations.add", """{"text":"Бас стоит, мелодия качается.","now":"2026-12-22T10:00:00Z"}"""),
            ("observations", """{"file":"<observations>"}"""),
            ("observations.edit", """{"file":"<observations>","id":"obs_0001","text":"Перед тоникой чаще E7.","now":"2026-12-23T10:00:00Z"}"""),
            ("observations.delete", """{"file":"<observations>","id":"obs_0001"}"""),
            ("observations.restore", """{"observation":{"id":"obs_0001","text":"В миноре перед тоникой часто E7.","createdAt":"2026-12-19T10:00:00Z","updatedAt":"2026-12-19T10:00:00Z"}}"""),
        ],
        // The library's line of a piece (2.0, «Ваше место»; kit rules 108): stopped at the own phrase «тема», at the part
        // 2а, which has no name, and at bars that are neither.
        ["project.card"] =
        [
            ("project.card", """{"file":"<stoppedAtPhrase>","language":"ru"}"""),
            ("project.card", """{"file":"<stoppedAtPart>","language":"ru"}"""),
            ("project.card", """{"file":"<stoppedAtBars>","language":"en"}"""),
        ],
        // The hints to a stretch of a recording (brief 4.13.11): A minor with a bass that moves and an E named by the
        // musician; a stretch between two homes; one with no notes.
        ["recording.hints"] =
        [
            ("recording.hints", """{"startMs":0,"endMs":3000,"notes":[45,0,400,80,57,100,500,80,60,200,600,80,64,300,700,80,40,1000,1400,80,56,1100,1500,80,59,1200,1600,80,64,1300,1700,80,45,2000,2400,80,57,2100,2500,80,60,2200,2600,80,88,2300,2400,20],"names":[{"startMs":1000,"endMs":2000,"name":"E"}],"language":"ru"}"""),
            ("recording.hints", """{"startMs":0,"endMs":4000,"notes":[67,0,400,80,69,500,900,80,71,1000,1400,80,72,1500,1900,80],"home":0,"language":"en"}"""),
            ("recording.hints", """{"startMs":0,"endMs":1000,"notes":[]}"""),
        ],
        // The first bars of the reference recording of Für Elise read as a stretch from its third second (brief 4.12): as
        // heard, and with what the musician knows.
        ["recording.bars"] =
        [
            ("recording.bars", """{"milliseconds":200000,"parts":[{"index":0,"midi":"<played>"}],"sentFromMs":3000,"tempo":"live","language":"ru"}"""),
            ("recording.bars", """{"milliseconds":200000,"parts":[{"index":0,"midi":"<played>"}],"entered":{"signature":"3/4"},"key":{"fifths":0,"mode":"minor"},"language":"en"}"""),
        ],
    };

    /// <summary>
    /// The example's project file, as a JSON string's text, with the musician's phrase 1 «тема» (ticks 0–2880) and phrase 2
    /// (2880–5760) in the parts 2а and 2б, left at the passage <paramref name="onset"/>–<paramref name="end"/>; "" for a
    /// request without <paramref name="mark"/>.
    /// </summary>
    private static string StoppedAt(string request, string mark, int onset, int end)
    {
        if (!request.Contains(mark, StringComparison.Ordinal))
        {
            return "";
        }

        var facade = new MusicCoreFacade();
        int piece = Opened(facade, Piece, File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", Piece)), """{"language":"ru","id":"p_answers","now":"2026-12-22T08:00:00Z"}""");
        string[] calls =
        [
            "phrases.edit", """{"start": 2880}""",
            "phrases.edit", """{"start": 5760}""",
            "phrases.edit", """{"split": 4320}""",
            "phrases.edit", """{"name": {"at": 0, "name": "тема"}}""",
            "resume.save", $$"""{"at": {{onset}}, "passage": {"span": {"onset": {{onset}}, "end": {{end}} } }, "tempoShare": 0.7, "loop": true, "now": "2026-12-22T09:00:00Z"}""",
        ];
        for (int index = 0; index < calls.Length; index += 2)
        {
            Assert.DoesNotContain("error", facade.Call(piece, calls[index], calls[index + 1]), StringComparison.Ordinal);
        }

        return JsonEncodedText.Encode(facade.Call(piece, "project.save", """{"now":"2026-12-22T09:05:00Z"}"""), JavaScriptEncoder.UnsafeRelaxedJsonEscaping).ToString();
    }
}