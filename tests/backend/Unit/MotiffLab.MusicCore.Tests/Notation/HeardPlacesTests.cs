using System.Xml.Linq;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>
/// v1.8 з-4 (decision record 0037, section 7): a recording's notes written by the rhythm of the piece's Notes. An onset
/// within an eighth of a beat of a place of its bar in the Notes is written there, a triplet of the Notes as a triplet;
/// one played further from all of them, and every onset of a bar without a rhythm, as heard. Synthetic notes in 4/4.
/// </summary>
public class HeardPlacesTests
{
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";
    private static readonly XNamespace s_xml = XNamespace.Xml;

    private const long Quarter = CanonicalTime.TicksPerQuarter;

    private static readonly Bar s_bar = MeterMap.Default.GetBar(1);

    private static Note Note(string id, long onset, long duration, int pitch = 72) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = 0,
        Attribution = Attribution.Detected(0.4),
    };

    /// <summary>The places of a bar of the Notes whose notes start at <paramref name="onsets"/> within each beat.</summary>
    private static BeatPlaces Places(params long[] onsets) =>
        BeatPlaces.Of(s_bar, [.. Enumerable.Range(0, 4).SelectMany(beat => onsets.Select(onset => Note($"p{beat}-{onset}", (beat * Quarter) + onset, 60)))]);

    private static XDocument Write(Note[] notes, IReadOnlyList<BeatPlaces?>? places) =>
        XDocument.Parse(NotationGenerator.Generate(notes, MeterMap.Default, [], new Tick(4 * Quarter), asHeard: true, recording: true, places: places).Mei);

    private static XElement ById(XDocument mei, string id) =>
        Assert.Single(mei.Descendants(), element => (string?)element.Attribute(s_xml + "id") == id);

    [Fact]
    public void A_bars_places_are_where_its_notes_start_within_a_beat_and_an_onset_takes_the_nearest_within_an_eighth_of_a_beat()
    {
        BeatPlaces dotted = Places(0, 360);

        Assert.Equal([0L, 360L], dotted.Offsets);
        Assert.Equal(480 + 360, dotted.Nearest(480 + 330));
        Assert.Equal(960, dotted.Nearest(960 - 40));
        // An even pair against the print's dotted one: ¼ of a beat from the dotted place, played clearly otherwise.
        Assert.Null(dotted.Nearest(480 + 240));

        // A pickup of an 8th in 4/4 starts half-way through its beat: its places count from the beat, not the bar.
        Bar pickup = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(4, 4))], 240).GetBar(0);
        BeatPlaces upbeat = BeatPlaces.Of(pickup, [Note("a", 0, 120), Note("b", 120, 120)]);
        Assert.Equal(240, upbeat.Shift);
        Assert.Equal([0L, 240L, 360L], upbeat.Offsets);
        Assert.Equal(120, upbeat.Nearest(100));
    }

    [Fact]
    public void An_onset_near_a_triplet_of_the_Notes_is_written_as_the_triplet_and_one_played_otherwise_as_heard()
    {
        // Beat 2 played as a quarter and a note late in the beat: as heard, an 8th and two 16ths' worth; by the Notes'
        // triplet eighths, the last third of a triplet.
        Note[] notes = [Note("a", 0, 470), Note("b", Quarter, 290), Note("c", Quarter + 300, 170), Note("d", 2 * Quarter, 2 * Quarter)];

        XDocument heard = Write(notes, null);
        XDocument triplets = Write(notes, [Places(0, 160, 320)]);
        XDocument eighths = Write(notes, [Places(0, 240)]);

        Assert.Empty(heard.Descendants(s_mei + "tuplet"));
        XElement tuplet = Assert.Single(triplets.Descendants(s_mei + "tuplet"));
        Assert.Contains(tuplet.Descendants(), element => (string?)element.Attribute(s_xml + "id") == "c");
        Assert.Equal(("4", "8"), ((string)ById(triplets, "b").Attribute("dur")!, (string)ById(triplets, "c").Attribute("dur")!));
        // 60 ticks past the 8th's place, an eighth of a beat: still at it.
        Assert.Equal(["4", "8", "8", "2"], ById(eighths, "a").Parent!.Descendants(s_mei + "note").Select(note => (string)note.Attribute("dur")!));
        Assert.Empty(eighths.Descendants(s_mei + "tuplet"));
    }

    [Fact]
    public void A_bar_without_places_and_an_even_pair_against_a_dotted_one_are_written_as_heard()
    {
        Note[] even = [Note("a", 0, 230), Note("b", 240, 230), Note("c", Quarter, 3 * Quarter)];

        string heard = Write(even, null).ToString();

        Assert.Equal(heard, Write(even, [Places(0, 360)]).ToString());
        Assert.Equal(heard, Write(even, [null]).ToString());
    }
}