namespace MotiffLab.MusicCore.Notation;

/// <summary>Where note values may start in a bar (<see cref="BarValues"/>): on multiples of their own length or of the pulse, not across the middle.</summary>
/// <param name="Origin">Where a full bar would start: before the start of a pickup.</param>
/// <param name="Beat">
/// For notes heard in a recording, written for reading: the beat of the signature, whose common syncopations a note
/// takes as one value (<see cref="BarValues.Syncopation"/>); 0 for none, and never for rests.
/// </param>
internal readonly record struct ValueGrid(long Origin, long Pulse, long Middle, long Beat = 0);