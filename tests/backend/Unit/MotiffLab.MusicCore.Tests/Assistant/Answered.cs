using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>A checked answer as the assistant's tests read it.</summary>
internal static class Answered
{
    /// <summary>The words of a line, each link as [words → what it links].</summary>
    public static string Line(IEnumerable<AnswerInline> inlines) => string.Concat(inlines.Select(static inline =>
        inline.IsPlain ? inline.Text : $"[{inline.Text} → {inline.Fact ?? inline.Term ?? $"{inline.Bars!.From}-{inline.Bars.To}"}]"));
}