namespace MotiffLab.MusicCore;

/// <summary>How note names are written, by letters or by syllables (<see cref="Words.NotesSetting"/>); B is «си», never the German H.</summary>
public enum NoteNaming
{
    /// <summary>"C4", "F♯3", "B♭5": middle C is C4.</summary>
    Letters,

    /// <summary>"до¹", "фа♯", "Си♭": middle C is до¹ (до первой октавы), the small octave has no mark, the great octave a capital.</summary>
    Syllables,

    /// <summary>"do", "fa♯", "si♭": the syllables where the interface is not in Russian; the octave as a number.</summary>
    LatinSyllables,
}
