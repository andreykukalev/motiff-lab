namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The calls and requests of each answers file (<see cref="FacadeAnswersContractTests"/>), apart from how they are answered and kept.</summary>
public partial class FacadeAnswersContractTests
{
    /// <summary>The calls and requests each file keeps, in its order.</summary>
    private static readonly Dictionary<string, (string Call, string? Request)[]> s_files = new()
    {
        // A passage, and the same narrowed to a hand: "filter" names the hand only then.
        ["select"] =
        [
            ("select", """{"bars":{"first":4,"last":6}}"""),
            ("select", """{"bars":{"first":4,"last":6},"filter":{"hand":"right"}}"""),
        ],
        // The playback score the player loads: notes, pedal, tempos, the tempo shown, beats, bars and the hands.
        ["playback"] = [("playback", null)],
        // The metronome's click pattern (brief 4.4.8): the beat in two over the example's bars with a bar of silence after
        // two of clicks, for the engine's click with the notes, and a bar of three beats of it for the metronome's own.
        ["clicks"] =
        [
            ("playback.clicks", """{"what":"halves","clickBars":2,"silentBars":1}"""),
            ("metronome.clicks", """{"what":"halves","clickBars":2,"silentBars":1,"beats":3}"""),
        ],
        // The rhythm tools of 2.0 stage 3 on bars 1 to 4 of the example: the rhythm without pitch to play, the count over
        // the notes, the two hands' lanes and how the place's rhythm is made.
        ["rhythm"] =
        [
            ("select", """{"bars":{"first":1,"last":4}}"""),
            ("playback", """{"of":"rhythm"}"""),
            ("rhythm.count", null),
            ("rhythm.hands", null),
            ("rhythm.place", null),
        ],
        // «Аккорды по кругу» (brief 4.4.15): the bars of the example's opening with the chord each sounds, in English.
        ["chords"] = [("playback.chords", """{"span":{"onset":0,"end":6000},"language":"en"}""")],
        // «Гармония и строение» and the sheet of a chord (canvas B-03, B-18): the key of a place, a bar the app gave no name, the same
        // once the musician said its chord, and the bars of the round with it.
        ["harmony"] =
        [
            ("structure.key", """{"place":{"onset":0,"end":6000},"semitones":0}"""),
            ("ownReading.chord", """{"place":{"onset":240,"end":960},"semitones":0}"""),
            ("ownReading.edit", """{"chord":{"places":[{"onset":240,"end":960}],"step":5,"alter":0,"type":"minor"},"now":"2026-12-23T09:00:00Z"}"""),
            ("ownReading.chord", """{"place":{"onset":240,"end":960},"semitones":0}"""),
            ("playback.chords", """{"span":{"onset":0,"end":1680},"language":"en"}"""),
        ],
        // «Сыграть сразу» (brief 4.7.9): what the example's first line offers, in English.
        ["now"] = [("playback.now", """{"span":{"onset":0,"end":3840},"at":0,"language":"en"}""")],
        // «Как устроена» and the musician's own sections (canvas VP-01 to VP-12) on the example: what it states and counts, the app's version
        // on its own, a section marked, then what is counted by it and where the version parts from it, and the step back.
        ["structure"] =
        [
            ("structure", """{"semitones":0}"""),
            ("structure.count", null),
            ("structure.guess", """{"semitones":0}"""),
            ("ownReading.edit", """{"sectionFrom":0}"""),
            ("structure.count", null),
            ("structure.guess", """{"semitones":0}"""),
            ("ownReading", null),
        ],
        // The sources by the layers of 0030, built as SourceLayersFacadeTests builds them: the example's own file, a PDF
        // added and read again into other Notes (a group, an engine, a time), a recording kept on the iPad (a performance
        // view with its sound here, "nowhere" without it), the read Notes hidden from the switch, a second PDF removed (a
        // tombstone with its time), a version (Notes of no original, no group), and the working notes removed, what goes asked first. Each of the sheet's operations
        // answers the layers too.
        ["sources.layers"] =
        [
            ("sources.layers", """{"device":"ipad","here":[]}"""),
            ("sources.original.add", """{"device":"ipad","here":[],"kind":"pdf","fileName":"Nocturne.pdf","kept":"file","data":"<pdf>","pages":1,"now":"2026-11-15T09:00:00Z"}"""),
            ("sources.notes.recognise", """{"device":"ipad","here":[],"original":"src_pdf","musicXml":"<scan>","engine":"homr 0.8.0","pages":1,"now":"2026-11-15T10:00:00Z"}"""),
            ("sources.original.add", """{"device":"ipad","here":[],"kind":"audio","fileName":"Live.m4a","kept":"device","durationMs":161000,"now":"2026-11-15T11:00:00Z"}"""),
            ("sources.view.hide", """{"device":"ipad","here":["src_rec"],"id":"n_2","hidden":true}"""),
            ("sources.original.add", """{"device":"ipad","here":["src_rec"],"kind":"pdf","fileName":"Henle.pdf","kept":"file","data":"<otherPdf>","pages":1,"now":"2026-11-15T12:00:00Z"}"""),
            ("sources.original.remove", """{"device":"ipad","here":["src_rec"],"id":"src_pdf_2","withNotes":false,"now":"2026-11-15T12:30:00Z"}"""),
            ("performance.add", """{"name":"Official","file":"<scan>","fileName":"Official.musicxml","now":"2026-11-15T13:00:00Z"}"""),
            ("sources.layers", """{"device":"ipad","here":["src_rec"]}"""),
            ("sources.layers", """{"device":"ipad","here":[]}"""),
            ("sources.notes.removing", """{"id":"n_1","now":"2026-12-30T12:00:00Z"}"""),
            ("sources.notes.remove", """{"device":"ipad","here":[],"id":"n_1","now":"2026-12-30T12:00:00Z"}"""),
        ],
        // A recording's saved segments, marks and sound (project file version 24, decision record 0042), as
        // RecordingFacadeTests makes them, on the example with a recording added: nothing yet, a segment and a mark, the
        // mark named and given an end, the segment removed ("removed") and put back, the sound set, its pitch reset and
        // the whole of it. Every call answers the recording's whole state with the sound's limits.
        ["recording"] =
        [
            ("sources.original.add", """{"device":"ipad","here":[],"kind":"audio","fileName":"Live.m4a","kept":"device","durationMs":161000,"now":"2026-12-16T09:00:00Z"}"""),
            ("recording.segments", """{"original":"src_rec"}"""),
            ("recording.segment.add", """{"original":"src_rec","startMs":42000,"endMs":58500,"name":"Bridge","now":"2026-12-16T09:01:00Z"}"""),
            ("recording.segment.add", """{"original":"src_rec","startMs":12000,"now":"2026-12-16T09:02:00Z"}"""),
            ("recording.segment.change", """{"original":"src_rec","id":"sg_0002","name":"Entry","endMs":20000}"""),
            ("recording.segment.remove", """{"original":"src_rec","id":"sg_0001"}"""),
            ("recording.segment.add", """{"original":"src_rec","restore":{"id":"sg_0001","name":"Bridge","startMs":42000,"endMs":58500,"createdAt":"2026-12-16T09:01:00.0000000+00:00"}}"""),
            ("recording.sound.set", """{"original":"src_rec","speedPercent":70,"pauseMs":2000,"semitones":-2,"cents":15}"""),
            ("recording.sound.reset", """{"original":"src_rec","what":"pitch"}"""),
            ("recording.sound.reset", """{"original":"src_rec"}"""),
        ],
        // A bar's notes to correct on the piece opened strictly, as MusicCoreFacadeTests and AssistantFacadeTests correct
        // them: none yet (notes on the beat and off it), a note changed, one taken out and put back by an undo, the first
        // put back as imported; the note editor's draft (a note added and set, one taken out, an undo, a reset, Cancel,
        // and one taken out kept by Save); the assistant's draft accepted and undone whole; and a bar taken from a version,
        // whose notes taken are not corrected here. No layer: none of the layer's fields.
        ["corrections"] =
        [
            ("corrections", """{"bar":2}"""),
            ("corrections.change", """{"bar":2,"id":"n_0010","pitch":1,"onset":0,"length":0,"velocity":0}"""),
            ("corrections.remove", """{"bar":2,"id":"n_0013"}"""),
            ("corrections.undo", """{"bar":2}"""),
            ("corrections.revert", """{"bar":2,"id":"n_0010"}"""),
            ("corrections.begin", """{"bar":2}"""),
            ("corrections.add", """{"bar":2,"onset":1260,"pitch":62,"length":120}"""),
            ("corrections.set", """{"bar":2,"id":"a1","onset":1380,"pitch":62,"length":60}"""),
            ("corrections.remove", """{"bar":2,"id":"n_0011"}"""),
            ("corrections.undo", """{"bar":2}"""),
            ("corrections.reset", """{"bar":2}"""),
            ("corrections.discard", """{"bar":2}"""),
            ("corrections.begin", """{"bar":2}"""),
            ("corrections.remove", """{"bar":2,"id":"n_0012"}"""),
            ("corrections.save", """{"bar":2}"""),
            ("corrections.acceptDraft", """{"bar":2,"tool":"notes.edit","parameters":{"bars":{"from":2,"to":2},"edits":[{"kind":"remove","address":"2.R.1","bar":null,"hand":null,"start":null,"length":null,"pitch":null,"velocity":null}]},"index":0}"""),
            ("corrections.undoDraft", """{"bar":2}"""),
            ("performance.add", """{"name":"Live","midi":"<played>","now":"2026-11-15T13:00:00Z"}"""),
            ("performance.take", """{"id":"perf_1","bars":[5]}"""),
            ("corrections", """{"bar":5}"""),
        ],
        // The corrections laid over the notes one by one (the layer of version 0.5), on a project file built as
        // EditsLayerFacadeTests builds its stale one: a note changed and one taken out that fit, and four that no longer do
        // as the notes are now (one laid on a near note of its pitch, one whose note is gone, one whose note is different
        // now, a note added under an id the notes already have). Then one dropped, the layer off and on again, and the
        // correction laid on a near note put back.
        ["corrections.layer"] =
        [
            ("corrections", """{"bar":2}"""),
            ("corrections.drop", """{"bar":2,"noteIds":["n_9999"]}"""),
            ("corrections.layer", """{"on":false,"bar":2}"""),
            ("corrections", """{"bar":2}"""),
            ("corrections.layer", """{"on":true,"bar":2}"""),
            ("corrections.revert", """{"bar":2,"id":"n_0014"}"""),
        ],
        // A version with a bar taken into the notes, as files saved before version 1.1 hold one (the bar-by-bar merge left
        // the iPad, ADR 0034 section 8): the example played with three notes more in bar 5, as MusicCoreFacadeTests plays
        // it, every bar the comparison is sure of taken, and the bar restored.
        ["performance.taken"] =
        [
            ("performance.add", """{"name":"Live","midi":"<played>","now":"2026-11-15T13:00:00Z"}"""),
            ("performance.takeAll", """{"id":"perf_1"}"""),
            ("performance.restore", """{"id":"perf_1","bars":[5]}"""),
        ],
        // The musician's own phrases (decision record 0043, contract 18): the piece with none; two boundaries set, the
        // second phrase divided, the phrase and its second part named, the first boundary dragged a little before its note
        // (snapped to the nearest), the place stopped at, where the arrow back goes from the part, the part's boundary
        // taken away, and the first two phrases side by side («Две фразы рядом»).
        ["phrases.marks"] =
        [
            ("phrases", null),
            ("phrases.edit", """{"start":2880}"""),
            ("phrases.edit", """{"start":5760}"""),
            ("phrases.edit", """{"split":4320}"""),
            ("phrases.edit", """{"name":{"at":2880,"name":"Ответ"}}"""),
            ("phrases.edit", """{"name":{"at":4320,"part":true,"name":"повтор"}}"""),
            ("phrases.edit", """{"move":{"from":2880,"to":2500}}"""),
            ("phrases.edit", """{"remember":4800}"""),
            ("phrases.neighbour", """{"place":{"onset":4320,"end":5760},"cursor":0,"after":false}"""),
            ("phrases.edit", """{"remove":4320}"""),
            ("places.compare", """{"first":{"onset":0,"end":2880},"second":{"onset":2880,"end":5760}}"""),
            ("phrases.edit", """{"make":{"onset":7680,"end":10560}}"""),
            ("phrases.edit", """{"unmake":0}"""),
        ],
        // The sources of a piece that is only its PDF, with a bookmark on its pages: no working notes, and page marks.
        ["sources.layers.pdf"] = [("sources.layers", """{"device":"ipad","here":[]}""")],
        // The piano roll's data (step B7): the notes and bars packed as the roll reads them, with their names spelled for
        // the keys in the piece's language, as the roll asks it while the player chose no naming of their own.
        ["roll"] = [("roll", null)],
        // The guitar version (version 1.9, я-1, decision record 0038): bars 1–4 with the melody and the chords, the capo
        // chosen, notes over tablature: the MEI, each note's string and fret with the other places it could take, the chords
        // with their shapes and the legend, and the facts; each note's left-hand finger (version 1.10, guitar-fingers-core),
        // and bars 1–2 at «Мелодия и бас» with "fingers": the fingers in the MEI and where the hand moves in the facts.
        ["guitar.view"] =
        [
            ("guitar.view", """{"level":"melodyAndChords","capo":"auto","strategy":"comfortable","display":"both","bars":{"first":1,"last":4}}"""),
            ("guitar.view", """{"level":"melodyAndBass","display":"both","fingers":true,"bars":{"first":1,"last":2}}"""),
        ],
        // The suggested piano fingering (version 1.10, fingering-core, decision record 0039): bars 1–4, both hands, every
        // strategy (those giving the same fingers answered once), each note's finger inferred with its confidence, the facts.
        ["fingering.suggest"] = [("fingering.suggest", """{"bars":{"first":1,"last":4}}""")],
        // «Подписи опорных нот» (2.0 stage 3, brief 4.5.9): the reference notes of bars 1–8 with their names.
        ["reading.anchors"] = [("reading.anchors", """{"bars":{"first":1,"last":8}}""")],
        // The path memory (version 1.16, decision record 0040, project file 22): «Как сыграть» opened at the first bars, the
        // next bars heard whole, and the places named in English, the latest the place heard.
        ["path"] =
        [
            ("path.step", """{"span":{"onset":0,"end":2880},"door":"howToPlay","now":"2026-12-08T10:00:00Z"}"""),
            ("path.step", """{"span":{"onset":2880,"end":6000},"door":"listen","now":"2026-12-08T10:05:00Z"}"""),
            ("path", """{"language":"en"}"""),
        ],
        // The guitar draft (version 1.9, я-2, decision record 0038 section 8, project file 21): «Сохранить для гитары» with
        // the guitar version shown (the sources with the draft's "guitar"), its bars 1–4 read with the draft's places, the
        // first E on the 5th fret of string 2 («другая струна», the player's step), bar 1 read with it chosen and its fact,
        // and the step undone by drafts.undo; then bar 1 with "fingers" (version 1.10, guitar-fingers-core).
        ["drafts.guitar"] =
        [
            ("drafts.newGuitar", """{"level":"melodyAndChords","capo":"auto","strategy":"comfortable","now":"2026-11-20T10:00:00Z"}"""),
            ("drafts.guitar", """{"draft":"d_0001","display":"both","bars":{"first":1,"last":4}}"""),
            ("drafts.guitarString", """{"draft":"d_0001","note":"v_0001.n_0003","string":2,"fret":5,"now":"2026-11-20T10:05:00Z"}"""),
            ("drafts.guitar", """{"draft":"d_0001","display":"tab","bars":{"first":1,"last":1}}"""),
            ("drafts.undo", """{"draft":"d_0001"}"""),
            ("drafts.guitar", """{"draft":"d_0001","display":"both","fingers":true,"bars":{"first":1,"last":1}}"""),
        ],
        // The piece in another key (version 1.10, «Другая тональность»): bars 1–2 written in C minor with the key shown and
        // the original and the circle, the guitar version's tablature of bars 1–2 in it with the capo chosen again, and
        // «Сохранить в этой тональности»: a draft of the whole piece named by its key (the sources).
        ["key"] =
        [
            ("notation", """{"semitones":3,"bars":{"first":1,"last":2}}"""),
            ("guitar.view", """{"level":"melodyAndChords","capo":"auto","display":"tab","semitones":3,"bars":{"first":1,"last":2}}"""),
            ("drafts.newInKey", """{"semitones":3,"now":"2026-12-04T10:00:00Z"}"""),
        ],
        // A page sent as its readings by two engines (version 1.3, ADR 0035 section 5): the example's first page as homr and
        // copisteria read it, merged staff by staff; the page answers each bar's level and the engines that gave each staff.
        ["scan.join.readings"] = [("scan.join", """{"pages":[[{"engine":"homr 0.7.0","musicxml":"<homrPage>"},{"engine":"copisteria","musicxml":"<copisteriaPage>"}]]}""")],
        // The open answer (the project's summary on a card and the piece without its notes) and the piece with its notes,
        // bars, start choices and import report.
        ["open"] = [("open", null), ("piece", null)],
        // What the player selects and is told (0018, sections 7 and 11): Piece DNA with no selection, bars 1–4 selected,
        // what was understood about them with each fact's Try chips, the circle of fifths, and Piece DNA with the selection.
        ["understand"] =
        [
            ("dna", null),
            ("select", """{"bars":{"first":1,"last":4}}"""),
            ("understand", null),
            ("circle", null),
            ("dna", """{"ideas":"musical"}"""),
        ],
        // A variation (0018, section 8): bars 1–4, a Try chip applied, the chain with its step and result, the notes of bars
        // 1–2 as written, and the catalogue of operations and Keep, in English and in Russian.
        ["variation"] =
        [
            ("select", """{"bars":{"first":1,"last":4}}"""),
            ("try", """{"chip":"v11.passing"}"""),
            ("variation", null),
            ("notation", """{"bars":{"first":1,"last":2}}"""),
            ("catalogue", null),
            ("catalogue", """{"language":"ru"}"""),
        ],
        // What the player keeps with the piece, opened at a fixed time: a stroke in the margin, a margin note, a highlight and
        // a fingering (the score's marks), a bookmark, resume points, a variation kept as an idea, Check, the settings, «Ноты крупнее» (project file 19) and the project's summary
        // after its details change.
        ["marks"] =
        [
            ("ink.add", """{"strokes":[{"id":"s1","tool":"pen","colour":"carmine","size":2,"bar":0,"u":0.1,"v":0.2,"points":[0,0,0.5,1,1,0.5],"pressure":0.5,"margin":"left"}]}"""),
            ("note.add", """{"bars":{"first":1,"last":2},"text":"Lean into the E","now":"2026-11-15T10:00:00Z"}"""),
            ("highlight.add", """{"bars":{"first":1,"last":1},"notes":[]}"""),
            ("fingering.set", """{"noteId":"n_0001","finger":3}"""),
            ("marks", null),
            ("bookmark.add", """{"bars":{"first":1,"last":2},"title":"A","now":"2026-11-15T10:00:00Z"}"""),
            ("bookmarks", null),
            ("resume.save", """{"name":"Coda","now":"2026-11-15T09:00:00Z"}"""),
            ("resume.save", """{"id":"r_0001","passage":{"span":{"onset":1920,"end":3840},"filter":{"hand":"left"}},"overlays":["insights","pianoRoll"],"tempoShare":0.7,"hands":"left","loop":true,"focused":true,"now":"2026-11-15T11:00:00Z"}"""),
            ("resume", null),
            ("select", """{"bars":{"first":1,"last":4}}"""),
            ("try", """{"chip":"v11.passing"}"""),
            ("idea.keep", """{"name":"Half time","now":"2026-11-15T10:00:00Z"}"""),
            ("ideas", null),
            ("check", null),
            ("settings", null),
            ("lines.set", """{"starts":[0,6,12],"pages":[0,12]}"""), ("lines", null), ("lines.numbers", null),
            ("project.metadata", """{"title":"Für Elise","composer":"Beethoven","tags":["practise"]}"""),
        ],
        // The marks on a PDF's pages (0023), opened at a fixed time: two strokes, one in the margin, with its bookmark, and
        // the project's summary.
        ["document.marks"] =
        [
            ("document.ink.add", """{"strokes":[{"id":"s1","tool":"pen","colour":"carmine","size":2,"page":1,"u":0.1,"v":4,"points":[0,0,0.5,1,1,0.5],"pressure":0.5,"margin":"right"},{"id":"s2","tool":"pen","colour":"graphite","size":2,"page":1,"u":0.2,"v":9,"points":[0,0,1,1,1,0.5],"pressure":0.5}]}"""),
            ("document.marks", null),
            ("project", null),
        ],
    };
}