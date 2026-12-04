namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// A finger written by a note as MEI <c>fing</c> (decision record 0039): over a note of the right hand, under one of the
/// left. The player's own is written plain (the page draws it in graphite); one the app suggested carries
/// <c>type="suggested"</c>, which Verovio adds to its class, so the page draws it in plum.
/// </summary>
/// <param name="Below">
/// Where it stands when the staff's hand does not say: under the note when true (a guitar's bass, version 1.10), over it
/// when false; null by the note's hand.
/// </param>
internal readonly record struct WrittenFinger(int Finger, bool Suggested, bool? Below = null);