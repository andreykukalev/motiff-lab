using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Guitar;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// What the app named a draft by, beside the name it wrote then (project file 29): the same name can be said in any language.
/// A draft the musician named has none, and neither has one of an earlier file: its name is never guessed at.
/// </summary>
internal abstract record GivenName;

/// <summary>A new draft by its number, «Черновик 2» (<see cref="DraftLabels.NewName"/>).</summary>
internal sealed record NumberedName(int Number) : GivenName;

/// <summary>A draft of the whole piece in another key (<see cref="DraftLabels.InKey"/>).</summary>
/// <param name="Key">The key it is in; null where the piece states none.</param>
internal sealed record MovedName(int Semitones, MusicalKey? Key) : GivenName;

/// <summary>A guitar draft by its version (<see cref="GuitarDraft.Name"/>).</summary>
/// <param name="Semitones">How far it was moved; null for the piece's own key.</param>
/// <param name="Key">The key it was moved to; null when it was not, or where the piece states none.</param>
internal sealed record GuitarName(GuitarLevel Level, int? Semitones, MusicalKey? Key) : GivenName;

/// <summary>What this build cannot say, as the file held it: the name written is shown, and this is written back.</summary>
internal sealed record UnreadName(string Json) : GivenName;