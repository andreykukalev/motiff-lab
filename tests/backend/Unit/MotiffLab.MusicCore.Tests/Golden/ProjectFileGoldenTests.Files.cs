namespace MotiffLab.MusicCore.Tests.Golden;

/// <summary>The golden files the tests name, by the version that wrote each (README.md).</summary>
public partial class ProjectFileGoldenTests
{
    /// <summary>The worked file as version 0.5 wrote it, in version 15: an input, never rewritten.</summary>
    private const string Worked15 = "v15-worked.motiff.json";

    /// <summary>What versions 0.6 to 1.0 made of <see cref="Worked15"/>, in version 16: an input since version 17, never rewritten.</summary>
    private const string Worked16 = "v16-worked.motiff.json";

    /// <summary>What versions 1.1 to 1.5 made of <see cref="Worked15"/>, in version 17: an input since version 18, never rewritten.</summary>
    private const string Worked17 = "v17-worked.motiff.json";

    /// <summary>What version 1.6 made of <see cref="Worked15"/>, in version 18: an input since version 19, never rewritten.</summary>
    private const string Worked18 = "v18-worked.motiff.json";

    /// <summary>What version 1.7 made of <see cref="Worked15"/>, in version 19: an input since version 20, never rewritten.</summary>
    private const string Worked19 = "v19-worked.motiff.json";

    /// <summary>What version 1.8 made of <see cref="Worked15"/>, in version 20: an input since version 21, never rewritten.</summary>
    private const string Worked20 = "v20-worked.motiff.json";

    /// <summary>What version 1.9 to 1.15 made of <see cref="Worked15"/>, in version 21: an input since version 22, never rewritten.</summary>
    private const string Worked21 = "v21-worked.motiff.json";

    /// <summary>What versions 1.16 and 1.17 made of <see cref="Worked15"/>, in version 22: an input since version 23, never rewritten.</summary>
    private const string Worked22 = "v22-worked.motiff.json";

    /// <summary>What versions 1.18 and 1.19 made of <see cref="Worked15"/>, in version 23: an input since version 24, never rewritten.</summary>
    private const string Worked23 = "v23-worked.motiff.json";

    /// <summary>What versions 1.20 and 1.21 made of <see cref="Worked15"/>, in version 24: an input since version 25, never rewritten.</summary>
    private const string Worked24 = "v24-worked.motiff.json";

    /// <summary>What versions 1.22 to 1.24 made of <see cref="Worked15"/>, in version 25: an input since version 26, never rewritten.</summary>
    private const string Worked25 = "v25-worked.motiff.json";

    /// <summary>What versions 1.25 to 1.27 made of <see cref="Worked15"/>, in version 26: an input since version 27, never rewritten.</summary>
    private const string Worked26 = "v26-worked.motiff.json";

    /// <summary>What versions 1.28 to 1.31 made of <see cref="Worked15"/>, in version 27: an input since version 28, never rewritten.</summary>
    private const string Worked27 = "v27-worked.motiff.json";

    /// <summary>What today's writer makes of <see cref="Worked15"/> to <see cref="Worked27"/>, in version 28.</summary>
    private const string Worked = "v28-worked.motiff.json";

    /// <summary>The future file made while version 15 was today's: the version 15 file with version 16.</summary>
    private const string Future15 = "v16-future.motiff.json";

    /// <summary>The future file made while version 16 was today's: the version 16 file with version 17.</summary>
    private const string Future16 = "v17-future.motiff.json";

    /// <summary>The future file made while version 17 was today's: the version 17 file with version 18.</summary>
    private const string Future17 = "v18-future.motiff.json";
}