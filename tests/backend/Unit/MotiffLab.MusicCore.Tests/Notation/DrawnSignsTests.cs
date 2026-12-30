using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Notation;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>
/// «Как читать эти знаки» (v1.16, <see cref="DrawnSigns"/>, <see cref="SignCatalogue"/>): only the signs the score draws in
/// the selected bars, each kind once where it is first drawn, one short line each.
/// </summary>
public class DrawnSignsTests
{
    /// <summary>An MEI excerpt of bars 4 to 7 in 4/4 with two flats, as MeiWriter writes one.</summary>
    private const string Excerpt = """
        <mei xmlns="http://www.music-encoding.org/ns/mei" meiversion="5.1"><music><body><mdiv><score>
        <scoreDef meter.count="4" meter.unit="4" keysig="2f"><staffGrp>
        <staffDef n="1" lines="5" clef.shape="G" clef.line="2"/><staffDef n="2" lines="5" clef.shape="F" clef.line="4"/>
        </staffGrp></scoreDef>
        <section>
        <measure n="4"><staff n="1"><layer n="1"><note pname="c" oct="5" dur="4" accid="s"/><rest dur="4"/></layer></staff><dynam staff="1" tstamp="1">ff</dynam></measure>
        <measure n="5"><staff n="1"><layer n="1"><note pname="d" oct="5" dur="4" dots="1" tie="i"/><note pname="e" oct="5" dur="8" accid="n"/></layer></staff><dynam staff="1" tstamp="1">p</dynam><slur staff="1" startid="#a" endid="#b"/></measure>
        <scoreDef meter.count="3" meter.unit="4" keysig="1s"/>
        <measure n="6"><staff n="1"><layer n="1"><tuplet num="3" numbase="2"><note pname="g" oct="4" dur="8"/></tuplet></layer></staff><dynam staff="1" tstamp="1">f</dynam><dir staff="1" tstamp="1">rit.</dir></measure>
        <measure n="7"><staff n="1"><layer n="1"><note pname="a" oct="4" dur="4" accid="f"/></layer></staff><fermata staff="1" tstamp="1"/></measure>
        </section></score></mdiv></body></music></mei>
        """;

    private static (string Kind, string Where)[] Kinds(IReadOnlyList<DrawnSign> signs) => [.. signs.Select(static sign => (sign.Kind, sign.Where))];

    [Fact]
    public void Only_the_selected_bars_signs_are_listed_each_kind_once_where_it_is_first_drawn()
    {
        // Bars 5–6 of an excerpt from bar 4: bar 4's sharp, rest and ff are not listed; the clefs and the key signature in
        // force are, as each line starts with them; the time signature is not, as it is not written there.
        Assert.Equal(
            [
                ("treble", "at the start of each line"),
                ("bass", "at the start of each line"),
                ("keySignature", "at the start of each line"),
                ("dot", "bar 5"),
                ("tie", "bar 5"),
                ("natural", "bar 5"),
                ("dynamics", "bar 5"),
                ("slur", "bar 5"),
                ("timeSignature", "bar 6"),
                ("triplet", "bar 6"),
                ("ritardando", "bar 6"),
            ],
            Kinds(DrawnSigns.Of(Excerpt, 5, 6, atStart: false, Words.English)));

        // The bar a sign is first drawn in, for the page to show it there; none for what every line starts with.
        Assert.Equal([null, null, null, 5, 5, 5, 5, 5, 6, 6, 6], DrawnSigns.Of(Excerpt, 5, 6, atStart: false, Words.English).Select(static sign => sign.Bar));

        IReadOnlyList<DrawnSign> ru = DrawnSigns.Of(Excerpt, 5, 6, atStart: false, Words.Russian);
        Assert.Equal("Ключевые знаки, 2 бемоля (B, E): эти ноты на полтона ниже везде, пока не сказано иначе", ru[2].Text);
        Assert.Equal("p, f: громкость, p — тихо, f — громко", ru.Single(static sign => sign.Kind == "dynamics").Text);
        Assert.Equal("Размер 3/4: в такте 3 четверти, считайте до 3", ru.Single(static sign => sign.Kind == "timeSignature").Text);
        Assert.DoesNotContain(ru, static sign => sign.Kind is "sharp" or "rest" or "fermata" or "flat");
    }

    [Fact]
    public void A_clef_that_changes_in_a_bar_is_listed_there_once()
    {
        string changed = Excerpt.Replace("""<measure n="5"><staff n="1"><layer n="1">""", """<measure n="5"><staff n="1"><layer n="1"><clef sameas="#c"/></layer><layer n="2"><clef xml:id="c" shape="G" line="2" dis="8" dis.place="below"/>""", StringComparison.Ordinal);

        DrawnSign clef = Assert.Single(DrawnSigns.Of(changed, 5, 5, atStart: false, Words.English), static sign => sign.Kind == "trebleOctave");
        Assert.Equal(5, clef.Bar);
    }

    [Fact]
    public void A_key_change_in_the_selection_is_new_and_the_opening_time_signature_is_drawn_at_the_start()
    {
        IReadOnlyList<DrawnSign> fromStart = DrawnSigns.Of(Excerpt, 4, 7, atStart: true, Words.English);
        Assert.Equal(("timeSignature", "Time signature 4/4: 4 quarters a bar, count to 4", "bar 4"), (fromStart[0].Kind, fromStart[0].Text, fromStart[0].Where));
        Assert.Equal("bar 4", fromStart.Single(static sign => sign.Kind == "keySignature").Where);

        // From bar 6 the lines start with the new key signature, not the old one.
        DrawnSign changed = DrawnSigns.Of(Excerpt, 6, 7, atStart: false, Words.English).Single(static sign => sign.Kind == "keySignature");
        Assert.Equal(("New key signature, 1 sharp (F): these notes are a semitone higher from here", "bar 6"), (changed.Text, changed.Where));
    }

    [Fact]
    public void A_group_other_than_a_triplet_says_its_notes_in_the_russian_plural()
    {
        static string Group(string num, string numbase) => DrawnSigns.Of(
            Excerpt.Replace("""<tuplet num="3" numbase="2">""", $"""<tuplet num="{num}" numbase="{numbase}">""", StringComparison.Ordinal), 6, 6, atStart: false, Words.Russian)
            .Single(static sign => sign.Kind.StartsWith("tuplet", StringComparison.Ordinal)).Text;

        Assert.Equal("5 над нотами: 5 нот в длительность 4", Group("5", "4"));
        Assert.Equal("2 над нотами: 2 ноты в длительность 3", Group("2", "3"));
    }

    [Fact]
    public void Understand_is_refused_on_a_drafts_view_so_its_semitones_never_meet_the_drafts_own_key()
    {
        // The signs read the notes in the key "semitones" asks for, which a draft's view refuses (it keeps its own key):
        // understand stays refused on any view open only to be shown, so that refusal never fails it.
        MusicCoreFacade facade = Tests.Facade.DraftsFacadeTests.Opened("ru");
        facade.Call(1, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-11-20T10:00:00Z"}""");
        int view = JsonNode.Parse(facade.Call(1, "drafts.open", """{"draft": "d_0001"}"""))!["piece"]!.GetValue<int>();
        facade.Call(view, "select", """{"bars": {"first": 1, "last": 4}}""");

        Assert.Equal("readOnly", JsonNode.Parse(facade.Call(view, "understand", """{"semitones": 2}"""))!["error"]!.GetValue<string>());
    }

    [Fact]
    public void Fur_Elises_opening_bars_draw_the_time_signature_the_clefs_and_its_accidentals_and_a_key_view_its_key_signature()
    {
        var facade = new MusicCoreFacade();
        string path = Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml");
        int piece = JsonNode.Parse(facade.Open("FurElise.musicxml", File.ReadAllBytes(path), """{"language":"ru","naming":"syllables"}"""))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", """{"bars":{"first":1,"last":4}}""");

        JsonArray signs = JsonNode.Parse(facade.Call(piece, "understand", null))!["signs"]!.AsArray();
        Assert.Equal(
            ["timeSignature", "treble", "bass", "sharp", "natural", "rest"],
            signs.Select(static sign => sign!["kind"]!.GetValue<string>()));
        Assert.Equal("Размер 3/8: В такте 3 восьмых, считайте до 3", signs[0]!["name"]!.GetValue<string>() + ": " + signs[0]!["detail"]!.GetValue<string>());
        // Where the sign is first drawn, for the page to show it: the bar and its start; none for what every line starts with.
        Assert.Equal((1, 240), (signs[0]!["bar"]!.GetValue<int>(), signs[0]!["tick"]!.GetValue<int>()));
        Assert.Null(signs[1]!["bar"]);
        Assert.Null(signs[1]!["tick"]);

        // A minor a semitone up, as the score shows it in «Тональность»: B♭ minor, five flats on every line.
        JsonArray moved = JsonNode.Parse(facade.Call(piece, "understand", """{"semitones":1}"""))!["signs"]!.AsArray();
        JsonNode key = moved.Single(static sign => sign!["kind"]!.GetValue<string>() == "keySignature")!;
        Assert.StartsWith("Ключевые знаки, 5 бемолей (си, ми, ля, ре, соль)", key["name"]!.GetValue<string>());
    }
}