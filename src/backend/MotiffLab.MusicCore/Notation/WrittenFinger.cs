namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// A finger written by a note as MEI <c>fing</c> (decision record 0039): over a note of the right hand, under one of the
/// left. One the app suggested carries <c>type="suggested"</c>, which Verovio adds to its class. Since 2.0 only a guitar
/// version's fingers are written (0038 section 9): the piano's digits, the player's own and a suggestion's, are the
/// page's layer over the notes and never engraved (0039, the note of 22 December 2026).
/// </summary>
/// <param name="Below">
/// Where it stands when the staff's hand does not say: under the note when true (a guitar's bass, version 1.10), over it
/// when false; null by the note's hand.
/// </param>
internal readonly record struct WrittenFinger(int Finger, bool Suggested, bool? Below = null);