namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The calls and requests of the drafts' answers files (<see cref="FacadeAnswersContractTests"/>): the rest are in <c>FacadeAnswersContractTests.Files.cs</c>.</summary>
public partial class FacadeAnswersContractTests
{
    /// <summary>The calls and requests each of the drafts' files keeps, in its order.</summary>
    private static readonly Dictionary<string, (string Call, string? Request)[]> s_draftFiles = new()
    {
        // Drafts (0034, version 1.1; the iPad's step 5): the «В черновик» sheet with no draft yet, «Добавить» making a new
        // one (answered as the sources, the draft in the group and in the switch), the sheet again with the same music
        // offered first, bars 5–8 as a new place, the right hand on the shelf, the draft view with its place labels, and
        // the draft renamed.
        ["drafts"] =
        [
            ("drafts.sheet", """{"bars":{"first":1,"last":4}}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"part":"all","now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.sheet", """{"bars":{"first":1,"last":4},"part":"all"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"part":"right","draft":"d_0001","drop":"shelf","now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.rename", """{"device":"ipad","here":[],"draft":"d_0001","name":"Coda"}"""),
        ],
        // A place's приёмы (0034 section 4; the iPad's step 6): bars 1–4 as a new draft's place and bars 5–8 as its
        // variant, the приёмы with their numbers, positions and labels, the variant opened alone to hear it, one taken only
        // here (then taken by the notes), each step undone in turn, one left, «Взять всё уверенное», the right hand of bars 3–4 taken from the variant, and the
        // приёмы as that step left them.
        ["drafts.techniques"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"variant","place":"pl_0001","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.techniques", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.open", """{"draft":"d_0001","variant":"v_0002"}"""),
            ("drafts.take", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","technique":1,"bar":4,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.techniques", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
            ("drafts.leave", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","technique":1,"now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
            ("drafts.takeSure", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","now":"2026-11-20T10:20:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
            ("drafts.takeFrom", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","part":"right","span":{"onset":1440,"end":2880},"now":"2026-11-20T10:25:00Z"}"""),
            ("drafts.techniques", """{"draft":"d_0001","place":"pl_0001"}"""),
        ],
        // A place's приёмы where its variant is notes heard in a recording: each occurrence names the recording and the
        // stretch of it that occurrence was played in.
        ["drafts.techniques.heard"] = [("drafts.techniques", """{"draft":"d_0001","place":"pl_0001"}""")],
        // A draft's seams (0034 section 5; the iPad's step 7, the seam card): bars 1–4 and bars 5–8 as two places of a new
        // draft, the seam between them as alike, then the second place transposed a tone up and set to 60 a minute, the seam
        // with the key and tempo changed and «② в ля минор» and «Темп как в ①» offered, kept as it is, and undone.
        ["drafts.seams"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.seams", """{"draft":"d_0001"}"""),
            ("drafts.transpose", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","semitones":2,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.tempo", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","quarterNotesPerMinute":60,"now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.seams", """{"draft":"d_0001"}"""),
            ("drafts.leaveSeam", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","now":"2026-11-20T10:20:00Z"}"""),
            ("drafts.seams", """{"draft":"d_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // A draft's map (the iPad's step 7): two places and two variants on the shelf, the map with each place's variants
        // and the shelf, one variant put into the first place and the other as a new place, the first place transposed and
        // then given the variant as its base, which drops that step, the map again, the base undone (the step back) and then the step.
        ["drafts.map"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"part":"right","draft":"d_0001","drop":"shelf","now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"part":"left","draft":"d_0001","drop":"shelf","now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.place", """{"device":"ipad","here":[],"draft":"d_0001","variant":"v_0003","drop":"variant","place":"pl_0001","now":"2026-11-20T10:20:00Z"}"""),
            ("drafts.place", """{"device":"ipad","here":[],"draft":"d_0001","variant":"v_0004","drop":"place","now":"2026-11-20T10:25:00Z"}"""),
            ("drafts.transpose", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","semitones":2,"now":"2026-11-20T10:30:00Z"}"""),
            ("drafts.base", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0003","now":"2026-11-20T10:35:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // A place moved on the draft's map (version 1.4, F1): bars 5–8 put first, the map with the new order, and that undone.
        ["drafts.order"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.movePlace", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","index":0,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // A place's length (version 1.4, c-3b): bars 1–4 asked how long they are and made bars 1–6, the map with the new
        // label, and that undone.
        ["drafts.length"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.length", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.resize", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","bars":{"first":1,"last":6},"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // The tries of a place (build 1.35, #1146): bars 1–4 with nothing tried yet, «Проба 1» with the left hand in chords and
        // the dotted rhythm, a named try twice as long that cannot stand in the piece, the rows bar under bar, their
        // notes, a note of the first one moved by hand, another put in and that undone, and the first one taken away.
        ["drafts.tries"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.lanes", """{"draft":"d_0001"}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","pattern":"leftChords","octave":1,"now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","copy":true,"rhythm":"longer","name":"Slow","now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.lanes", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.notation", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.tryOffers", """{"draft":"d_0001","place":"pl_0001","variant":"v_0002"}"""),
            ("drafts.open", """{"draft":"d_0001","place":"pl_0001","variant":"v_0002","inTurn":"bars"}"""),
            ("drafts.tryNote", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","edit":"change","note":"n_0003","pitch":86,"now":"2026-11-20T10:11:00Z"}"""),
            ("drafts.tryNote", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","edit":"add","onset":360,"length":120,"now":"2026-11-20T10:12:00Z"}"""),
            ("drafts.tryNote", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","edit":"undo","now":"2026-11-20T10:13:00Z"}"""),
            ("drafts.tryNotes", """{"draft":"d_0001","place":"pl_0001","variant":"v_0002"}"""),
            ("drafts.removeTry", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","now":"2026-11-20T10:15:00Z"}"""),
        ],
        // A try put in the piece (build 1.37, #1148): the left hand in chords over bars 1–4, what stands and its row in the
        // draft, the try made another meter's, which takes it out, that undone, and what is written back.
        ["drafts.standing"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","pattern":"leftChords","name":"Chords","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.putIn", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.standing", "{}"),
            ("drafts.lanes", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","meter":[6,8],"now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
            ("drafts.takeOut", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.standing", "{}"),
        ],
        // «Сопровождение» of a place (build 1.37, #1152): the patterns it can be given, boogie-woogie shown before it is put,
        // put, one of its chords another and one silent, and what the assistant proposes instead.
        ["drafts.accompaniment"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.accompaniments", """{"draft":"d_0001"}"""),
            ("drafts.lanes", """{"draft":"d_0001","offer":{"accompaniment":"boogie"}}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","copy":true,"accompaniment":"boogie","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.try", """{"device":"ipad","here":[],"draft":"d_0001","variant":"v_0003","chords":[{"bar":0},{"bar":1,"step":1,"alter":0,"quality":"minor7"}],"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.lanes", """{"draft":"d_0001"}"""),
            ("drafts.call", """{"draft":"d_0001","place":"pl_0001","tool":"place.accompaniment","parameters":{"style":"stride","chords":null},"now":"2026-11-20T10:15:00Z"}"""),
        ],
        // A приём carried into another place (version 1.4, c-3b): bars 5–8 as a variant of the place of bars 1–4, whose
        // simplification of bar 4 is carried into a second place of bars 1–4, its приёмы there, and that undone.
        ["drafts.carry"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"variant","place":"pl_0001","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"draft":"d_0001","drop":"place","now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.carryPlaces", """{"draft":"d_0001","place":"pl_0001","technique":1}"""),
            ("drafts.carry", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","technique":1,"to":"pl_0002","now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.techniques", """{"draft":"d_0001","place":"pl_0002"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // «Найти на записи» (version 1.4, F2): the stretch of the recording heard as Notes n_2 that is the music of the place
        // of bars 1–4, put in as its variant, found again as that variant, and that undone.
        ["drafts.recording"] =
        [
            ("drafts.findOnRecording", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.addFromRecording", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","now":"2026-11-20T10:50:00Z"}"""),
            ("drafts.findOnRecording", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // The recording beside the draft (build 1.37, #1152): its sound under the place, the notes recognised in it, the
        // stretch as the musician set it, and the row taken away.
        ["drafts.beside"] =
        [
            ("drafts.beside", """{"device":"ipad","here":[],"draft":"d_0001","original":"src_rec","now":"2026-11-20T10:50:00Z"}"""),
            ("drafts.lanes", """{"draft":"d_0001"}"""),
            ("drafts.beside", """{"device":"ipad","here":[],"draft":"d_0001","show":"notes","now":"2026-11-20T10:51:00Z"}"""),
            ("drafts.lanes", """{"draft":"d_0001"}"""),
            ("drafts.beside", """{"device":"ipad","here":[],"draft":"d_0001","ms":{"from":1000,"to":9000},"show":"sound","now":"2026-11-20T10:52:00Z"}"""),
            ("drafts.beside", """{"device":"ipad","here":[],"draft":"d_0001","original":null,"now":"2026-11-20T10:53:00Z"}"""),
        ],
        // «Новый черновик» (version 1.5, d-11): bars 13–16 found on the recording n_2 before a draft is made, then made with it.
        ["drafts.recording.new"] = [("drafts.findNewOnRecording", """{"bars":{"first":13,"last":16}}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":13,"last":16},"recording":"n_2","now":"2026-11-26T10:00:00Z"}""")],
        // The register at a seam (version 1.2, the plan's answer 3): bars 5–8 two octaves up after bars 1–4, the seam saying
        // «② на октаву выше» and offering «② на октаву ниже», a transposition by −12.
        ["drafts.register"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.transpose", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","semitones":24,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.seams", """{"draft":"d_0001"}"""),
        ],
        // A bridge at a seam (version 1.2, the plan's answer 2): the second place a tone up, the seam offering «Связка · 3
        // кандидата», the candidates put as a place between, the draft view with it, the bass walk made its base, the place
        // left (removed) and that undone.
        ["drafts.bridge"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.transpose", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","semitones":2,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.seams", """{"draft":"d_0001"}"""),
            ("drafts.bridge", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.base", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0003","variant":"v_0005","now":"2026-11-20T10:20:00Z"}"""),
            ("drafts.leaveBridge", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0003","now":"2026-11-20T10:25:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // Anchors (version 1.2, the plan's answer 4): bars 1–8 as a place and bars 1–4 as its variant, its bar 1 confirmed to
        // be the base's bar 3, the приёмы worked out around it, the draft's map with the anchor over its bar, the anchor taken
        // away and that undone.
        ["drafts.anchors"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":8},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"draft":"d_0001","drop":"variant","place":"pl_0001","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.anchor", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","anchor":{"base":2880,"variant":0},"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.techniques", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.open", """{"draft":"d_0001"}"""),
            ("drafts.unanchor", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","variant":"v_0002","base":2880,"now":"2026-11-20T10:15:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // The assistant in a draft (version 1.2, decision record 0034 section 6, the plan's answer 7): what a turn sends about
        // a place, the приёмы read, a take proposed and heard after, accepted as the assistant's step and undone.
        ["drafts.assistant"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"variant","place":"pl_0001","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.context", """{"draft":"d_0001","place":"pl_0001"}"""),
            ("drafts.call", """{"draft":"d_0001","place":"pl_0001","tool":"place.techniques"}"""),
            ("drafts.call", """{"draft":"d_0001","place":"pl_0001","tool":"place.take","parameters":{"techniques":[1],"bar":null},"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.proposal", """{"draft":"d_0001","place":"pl_0001","tool":"place.take","parameters":{"techniques":[1],"bar":null},"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.accept", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0001","tool":"place.take","parameters":{"techniques":[1],"bar":null},"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.undo", """{"device":"ipad","here":[],"draft":"d_0001"}"""),
        ],
        // The seams' role in a draft: the bridge candidates read at the seam before the second place, the bass walk proposed
        // and accepted as a place between.
        ["drafts.assistant.bridge"] =
        [
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":1,"last":4},"now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.add", """{"device":"ipad","here":[],"bars":{"first":5,"last":8},"draft":"d_0001","drop":"place","now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.transpose", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","semitones":2,"now":"2026-11-20T10:10:00Z"}"""),
            ("drafts.call", """{"draft":"d_0001","place":"pl_0002","tool":"place.bridges"}"""),
            ("drafts.accept", """{"device":"ipad","here":[],"draft":"d_0001","place":"pl_0002","tool":"place.bridge","parameters":{"kind":"bassWalk"},"now":"2026-11-20T10:15:00Z"}"""),
        ],
        // The collage (version 1.2, the plan's answer 5): the drafts of another piece's project file listed, and bars 1–4 of
        // this piece added to the end of its draft, answered with that piece's file to save.
        ["drafts.collage"] =
        [
            ("project.drafts", """{"file":"<pieceA>","language":"en"}"""),
            ("drafts.add", """{"bars":{"first":1,"last":4},"file":"<pieceA>","draft":"d_0001","drop":"place","now":"2026-11-20T10:00:00Z"}"""),
        ],
    };
}