using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The changes of ownReading.edit to the musician's sections (canvas VP-05 to VP-12), each one step for Undo:
/// "section" {"onset", "end", "name", "was"}: a section marked; with "was", the tick a section starts at, that section
/// moved or renamed (its name stays when "name" is not sent, and a null or blank one takes it away);
/// "sections" {"places": [{"onset", "end", "name"}]}: several marked at once;
/// "sectionFrom" (a tick): a section started there, up to the next start or the piece's end; the first full bar takes its pickup with it;
/// "sectionEdge" {"from", "to"}: the edge of a section moved, with the section on its other side when they meet there;
/// "removeSection" (the tick it starts at).
/// </summary>
internal static class OwnSectionEdits
{
    /// <summary>The reading after the request's change to the sections, and what gave way to it; null where it asks for none.</summary>
    public static (OwnReading After, IReadOnlyList<GivenWay> GaveWay)? Edited(OwnReading own, Request request, MeterMap meter, Tick end) =>
        request.Has("section") ? Section(own, request.Object("section"), end)
        : request.Has("sections") ? Sections(own, request.Object("sections"), end)
        : request.Long("sectionFrom") is long from ? (own.WithSectionFrom(Start(own, from, meter, end), end), [])
        : request.Has("sectionEdge") ? (Edge(own, request.Object("sectionEdge"), end), [])
        : request.Long("removeSection") is long at ? (own.WithoutSection(SectionFrom(own, at)), [])
        : null;

    private static (OwnReading After, IReadOnlyList<GivenWay> GaveWay) Section(OwnReading own, Request section, Tick end)
    {
        OwnSection? was = section.Long("was") is long start ? SectionFrom(own, start) : null;
        var marked = new OwnSection(OwnReadingRequest.Within(section, end), section.Sends("name") ? section.Text("name") : was?.Name);
        // One only renamed is still the one set on its own Notes.
        marked = marked.Span == was?.Span ? marked with { Home = was.Home } : marked;
        OwnReading others = was is null ? own : own.WithoutSection(was);
        return (others.WithSection(marked), GivenWay.Under(others.Sections, [marked.Span]));
    }

    private static (OwnReading After, IReadOnlyList<GivenWay> GaveWay) Sections(OwnReading own, Request sections, Tick end)
    {
        OwnSection[] marked = [.. sections.Elements("places").Select(OwnReadingRequest.Fields).Select(place => new OwnSection(OwnReadingRequest.Within(place, end), place.Text("name")))];
        return marked.Length > 0
            ? (marked.Aggregate(own, static (reading, section) => reading.WithSection(section)), GivenWay.Under(own.Sections, [.. marked.Select(static section => section.Span)]))
            : throw FacadeException.BadRequest("\"sections\" needs \"places\", each {onset, end, name}.");
    }

    /// <summary>Where a section touched at <paramref name="from"/> starts: a touch of the first full bar means the piece's start, its pickup with it.</summary>
    private static Tick Start(OwnReading own, long from, MeterMap meter, Tick end)
    {
        Tick at = from >= 0 && from < end.Value ? new Tick(from) : throw FacadeException.BadRequest("A section starts at a tick within the piece.");
        return at == meter.GetBar(1).Span.Onset && !own.Sections.Any(section => section.Span.Onset == at) ? Tick.Zero : at;
    }

    private static OwnReading Edge(OwnReading own, Request edge, Tick end) =>
        edge.Long("from") is long from and >= 0 && edge.Long("to") is long to and >= 0
            && own.WithEdge(new Tick(from), new Tick(to), end) is { } moved
            ? moved
            : throw FacadeException.BadRequest("\"sectionEdge\" is {from, to}: from where a section starts or ends, to a tick between the edges beside it.");

    private static OwnSection SectionFrom(OwnReading own, long onset) =>
        own.Sections.FirstOrDefault(section => section.Span.Onset.Value == onset) ?? throw FacadeException.BadRequest($"No section starts at {onset}.");
}