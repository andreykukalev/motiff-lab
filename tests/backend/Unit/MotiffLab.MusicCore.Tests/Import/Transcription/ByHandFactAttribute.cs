namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>A test run by hand only: skipped, and shown as skipped, unless every one of its environment variables is set.</summary>
[AttributeUsage(AttributeTargets.Method)]
internal sealed class ByHandFactAttribute : FactAttribute
{
    public ByHandFactAttribute(params string[] variables)
    {
        string[] missing = [.. variables.Where(variable => string.IsNullOrEmpty(Environment.GetEnvironmentVariable(variable)))];
        if (missing.Length > 0)
        {
            Skip = $"By hand only: set {string.Join(" and ", missing)} (Import/Transcription/Fixtures/README.md).";
        }
    }
}