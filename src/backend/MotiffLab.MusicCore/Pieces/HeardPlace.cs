using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>Where the music of a place lies in other notes: from the first of its bars they have to the last.</summary>
/// <param name="Begins">Whether the bar it begins in is there.</param>
/// <param name="Ends">Whether the bar it ends in is there.</param>
internal sealed record HeardPlace(TickSpan Span, bool Begins, bool Ends);