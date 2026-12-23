using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What the musician gave that a fact can stand on (rule 19).</summary>
public enum SupportKind
{
    Chord,
    Key,
    Sections,
    Tempo,
}

/// <summary>One thing the musician gave that a fact stands on, for a screen to draw beside it and open (brief 4.6.4; canvas O-05 to O-07).</summary>
/// <param name="Text">«ваш аккорд, 13.», «ваша тональность», «ваши разделы».</param>
/// <param name="Spoken">The same in words for a screen reader: «ваш аккорд, такт 13».</param>
/// <param name="Span">The chord's place, or the stretch the key holds; null for what holds the whole piece.</param>
public sealed record FactSupport(SupportKind Kind, string Text, string Spoken, TickSpan? Span);