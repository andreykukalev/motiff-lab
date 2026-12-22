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
    };
}