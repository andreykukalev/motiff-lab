using System.Globalization;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;

using Xunit.Abstractions;

namespace MotiffLab.Api.Tests.CheckQuestions;

/// <summary>
/// The check-question set with a fake model, in CI: every kept question makes a turn within the limits in its language,
/// holds a fact the answer can stand on, and the model's answer linking it comes back whole. No network, nothing costs anything.
/// </summary>
public sealed class CheckQuestionsTests(CheckQuestionsTests.WithFakeModel api) : IClassFixture<CheckQuestionsTests.WithFakeModel>
{
    public static TheoryData<string> Questions => CheckQuestionSet.Ids;

    [Fact]
    public void The_set_holds_general_and_specific_questions_in_both_languages()
    {
        Assert.Equal(CheckQuestionSet.All.Count, CheckQuestionSet.All.Select(static question => question.Id).Distinct(StringComparer.Ordinal).Count());
        foreach (string kind in new[] { "general", "specific" })
        {
            Assert.All(new[] { "en", "ru" }, language => Assert.Contains(CheckQuestionSet.All, question => question.Kind == kind && question.Language == language));
        }

        Assert.Contains(CheckQuestionSet.All, static question => question.From is not null);
    }

    [Theory]
    [MemberData(nameof(Questions))]
    public async Task Each_question_goes_with_a_fact_to_stand_on_and_its_answer_comes_back(string id)
    {
        CheckQuestion question = CheckQuestionSet.Named(id);
        string[] given = [.. Facts(CheckQuestionSet.Context(CheckQuestionSet.Piece(question), question))];
        string fact = given.First(given => question.Near.Count == 0 || question.Near.Any(prefix => given.StartsWith(prefix, StringComparison.Ordinal)));
        api.Model.Script(question.Question, new ModelReply([], $"OK [[{fact}|this]].\n\n{{notes}}"));

        CheckRun run = await CheckQuestionSet.RunAsync(CheckQuestionSet.Client(api), api.Logs, question);

        Assert.InRange(run.LargestTurn, 1, TurnRequest.MaxBytes);
        Assert.Equal(["Answer"], run.Outcomes);
        Assert.Equal([fact], run.Linked);
    }

    /// <summary>The ids of the facts in the app's layer of <paramref name="context"/>.</summary>
    private static IEnumerable<string> Facts(JsonElement context) =>
        context.GetProperty("layers").GetProperty("app").EnumerateArray().SelectMany(static part => part.GetProperty("items").EnumerateArray()).Select(static fact => fact.GetProperty("id").GetString()!);

    /// <summary>The API with the fake model, the check account allowed and no daily cap to speak of.</summary>
    public sealed class WithFakeModel : AssistantApiTests.WithModel
    {
        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.UseSetting("Assistant:Allowed", "allowed-check");
            builder.UseSetting("Assistant:DailyRequests", "1000");
        }
    }
}

/// <summary>
/// The check-question set against the real model, run only by hand (README.md): it costs money, so it never runs in CI.
/// It writes a report of every answer; at most 5 % of the questions may stay without one.
/// </summary>
public sealed class CheckQuestionsRealModelTests(CheckQuestionsRealModelTests.WithRealModel api, ITestOutputHelper output) : IClassFixture<CheckQuestionsRealModelTests.WithRealModel>
{
    /// <summary>The switch that runs it: MOTIFF_CHECK_QUESTIONS=real, with the model's settings as Assistant__* variables.</summary>
    public const string Switch = "MOTIFF_CHECK_QUESTIONS";

    [RealModelFact]
    public async Task The_real_model_answers_the_check_questions_in_the_answers_format()
    {
        var runs = new List<CheckRun>();
        foreach (CheckQuestion question in CheckQuestionSet.All)
        {
            runs.Add(await CheckQuestionSet.RunAsync(CheckQuestionSet.Client(api), api.Logs, question));
        }

        string report = Report(runs);
        string path = Environment.GetEnvironmentVariable("MOTIFF_CHECK_QUESTIONS_REPORT") is { Length: > 0 } named ? named : Path.Combine(AppContext.BaseDirectory, "check-questions-report.md");
        await File.WriteAllTextAsync(path, report);
        output.WriteLine($"Report: {path}");
        output.WriteLine(report);
        Assert.InRange(runs.Count(static run => !run.Answered), 0, runs.Count * 5 / 100);
    }

    private static string Report(IReadOnlyList<CheckRun> runs)
    {
        var text = new StringBuilder("| Question | Outcomes | Tool calls | Characters | Parts | Linked | Answer |\n| --- | --- | --- | --- | --- | --- | --- |\n");
        foreach (CheckRun run in runs)
        {
            string answer = run.Text.ReplaceLineEndings(" ").Replace("|", "/", StringComparison.Ordinal);
            text.Append(CultureInfo.InvariantCulture, $"| {run.Question.Id} | {string.Join(" → ", run.Outcomes)} | {run.ToolCalls} | {run.Text.Length} | {Parts(run)} | {string.Join(" ", run.Linked)} | {answer} |\n");
        }

        return text.Append(CultureInfo.InvariantCulture, $"\nWithout an answer: {runs.Count(static run => !run.Answered)} of {runs.Count}.\n").ToString();
    }

    /// <summary>The sources of the answer's parts, in order.</summary>
    private static string Parts(CheckRun run) =>
        run.Answered ? string.Join(" ", run.Reply.GetProperty("answer").GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("source").GetString())) : "";

    /// <summary>A test that runs only when <see cref="Switch"/> is "real"; skipped otherwise, as in CI.</summary>
    private sealed class RealModelFactAttribute : FactAttribute
    {
        public RealModelFactAttribute()
        {
            if (Environment.GetEnvironmentVariable(Switch) != "real")
            {
                Skip = $"By hand only, against the real model: {Switch}=real (CheckQuestions/README.md).";
            }
        }
    }

    /// <summary>The API with the model its settings choose (the Assistant__* environment variables), the check account allowed.</summary>
    public sealed class WithRealModel : AssistantApiTests.WithModel
    {
        protected override AssistantModelChoice? Choice => null;

        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.UseSetting("Assistant:Allowed", "allowed-check");
            builder.UseSetting("Assistant:DailyRequests", "1000");
        }
    }
}