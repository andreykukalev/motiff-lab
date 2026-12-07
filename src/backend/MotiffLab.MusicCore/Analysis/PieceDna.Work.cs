namespace MotiffLab.MusicCore.Analysis;

/// <summary>Piece DNA's work strip (v1.15 «Полоса работы»): the rule and its words are <see cref="PieceWork"/>'s.</summary>
public sealed partial record PieceDna
{
    /// <summary>How much work the piece holds and where; null for a piece too short to say (<see cref="PieceWork.FewestBars"/>) or not measured.</summary>
    public PieceWork? Work { get; init; }
}