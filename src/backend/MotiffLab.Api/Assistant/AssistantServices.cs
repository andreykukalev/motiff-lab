namespace MotiffLab.Api.Assistant;

/// <summary>What the assistant's relay works with (0028, section 4): whose model answers, its gates and its counts.</summary>
internal static class AssistantServices
{
    /// <summary>The app's model, if any (none until a provider is configured), Claude on a musician's own key, and the limits.</summary>
    public static IServiceCollection AddAssistant(this IServiceCollection services, IConfiguration config)
    {
        services.AddSingleton(made => AssistantModels.Create(config, made.GetRequiredService<ILoggerFactory>().CreateLogger("MotiffLab.Api.Assistant")));
        services.AddSingleton<OwnKeyModels>();
        services.AddSingleton(_ => AssistantOptions.From(config));
        services.AddSingleton<StrongAnswers>();
        return services.AddSingleton<AssistantUsage>();
    }
}