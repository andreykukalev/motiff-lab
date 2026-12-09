namespace MotiffLab.MusicCore.Analysis;

/// <summary>Piece DNA's harmony scheme (v1.19 «Схема гармонии»): the rule and its words are <see cref="Analysis.HarmonyMap"/>'s.</summary>
public sealed partial record PieceDna
{
    /// <summary>The scheme of the harmony lane, read once the lane's doubts are known; null where it is not asked for.</summary>
    internal HarmonyMap? HarmonyMap { get; init; }
}
