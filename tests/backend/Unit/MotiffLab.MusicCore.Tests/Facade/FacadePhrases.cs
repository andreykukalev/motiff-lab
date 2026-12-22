using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The musician's phrases set through the facade, for tests of what is read over them (decision record 0043): a piece
/// opens with none, and nothing finds any.
/// </summary>
internal static class FacadePhrases
{
    /// <summary>Sets <paramref name="phrases"/>' boundaries one by one, as the musician would (phrases.edit "start"); the last answer.</summary>
    public static JsonElement Mark(MusicCoreFacade facade, int piece, OwnPhrases phrases)
    {
        JsonElement answer = default;
        foreach (long end in phrases.Ends.Select(static end => end.Value))
        {
            answer = JsonDocument.Parse(facade.Call(piece, "phrases.edit", $$"""{"start":{{end}}}""")).RootElement.Clone();
            Assert.False(answer.TryGetProperty("error", out _), answer.GetRawText());
        }

        return answer;
    }

    /// <summary>Sets a boundary every <paramref name="ticks"/> from the piece's start (at the first note from there) for as long as the piece runs; how many phrases that made.</summary>
    public static int MarkEvery(MusicCoreFacade facade, int piece, long ticks)
    {
        int phrases = 0;
        for (long at = ticks; at < 4_000_000; at += ticks)
        {
            JsonElement answer = JsonDocument.Parse(facade.Call(piece, "phrases.edit", $$"""{"start":{{at}}}""")).RootElement;
            if (answer.TryGetProperty("error", out _))
            {
                return phrases;
            }

            phrases = answer.GetProperty("phrases").GetArrayLength();
        }

        throw new InvalidOperationException("The piece never ended.");
    }
}