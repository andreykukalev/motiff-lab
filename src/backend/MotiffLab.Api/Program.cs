using System.Text.RegularExpressions;

using Azure.Identity;

using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Azure.Cosmos;

using MotiffLab.Api;
using MotiffLab.Api.Assistant;
using MotiffLab.Api.Feedback;
using MotiffLab.Api.OwnChatProbe;

// The Motiff Lab API (decision record 0014): a signed-in player's projects, with their sessions and sources,
// saved in Cosmos DB. Players sign in through Microsoft Entra External ID; every document is the player's own.
// Saving online is Pro (0018, section 12): the account's plan is an app role in the token (MotiffLab.MusicCore.Accounts.Plans).
// The assistant's relay (0028) passes one turn of a conversation to the model behind IAssistantModel; it stores nothing.
// «Написать нам» (0055) passes a message on to the support mailbox, without a sign-in; it stores nothing either.
WebApplicationBuilder builder = WebApplication.CreateBuilder(args);
IConfiguration config = builder.Configuration;

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        // The External ID tenant's authority, https://<tenant>.ciamlogin.com/<tenant id>/v2.0, and the API's client id.
        options.Authority = config["Auth:Authority"];
        options.Audience = config["Auth:Audience"];
        options.MapInboundClaims = false;
    });
builder.Services.AddAuthorizationBuilder()
    .AddPolicy(Player.Policy, policy => policy.RequireAuthenticatedUser().RequireClaim("oid").RequireAssertion(context => Player.HasScope(context.User, Player.Scope)))
    .AddPolicy(Player.UsagePolicy, policy => policy.RequireAuthenticatedUser().RequireClaim("oid").RequireAssertion(context => Player.HasScope(context.User, Player.ScanScope)));

builder.Services.AddCors(options => options.AddDefaultPolicy(policy => policy
    .SetIsOriginAllowed(AllowedOrigins(config))
    .AllowAnyHeader()
    .WithMethods("GET", "PUT", "POST", "DELETE")
    .WithExposedHeaders("ETag", TestReset.Header)
    .SetPreflightMaxAge(TimeSpan.FromMinutes(10))));

// Created on first use, so the tests can put their own stores in its place.
builder.Services.AddSingleton(_ =>
{
    string endpoint = config["Cosmos:Endpoint"] ?? throw new InvalidOperationException("Cosmos:Endpoint is not set.");
    // Signs in as the app's managed identity (AZURE_CLIENT_ID); no account key is used.
    var client = new CosmosClient(endpoint, new DefaultAzureCredential(), new CosmosClientOptions
    {
        UseSystemTextJsonSerializerWithOptions = new System.Text.Json.JsonSerializerOptions(System.Text.Json.JsonSerializerDefaults.Web),
        ApplicationName = "motiff-lab-api",
    });
    return client.GetContainer(config["Cosmos:Database"] ?? "motifflab", config["Cosmos:Container"] ?? "projects");
});
builder.Services.AddSingleton<IProjectStore, CosmosProjectStore>();
builder.Services.AddSingleton<IUsageStore, CosmosUsageStore>();
builder.Services.AddSingleton<UsageBook>();

builder.Services.AddAssistant(config);
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddFeedback(config);
builder.Services.AddOwnChatProbe();

WebApplication app = builder.Build();
app.UseCors();
app.UseAuthentication();
app.UseAuthorization();
app.MapGet("/health", () => Results.Ok(new { service = "motiff-lab-api" }));
app.MapProjects();
app.MapAccount();
app.MapUsage();
app.MapProfile();
app.MapAssistant();
app.MapFeedback();
app.MapOwnChatProbe();
app.Run();

// The web app, and its pull request previews by pattern; a native app sends no origin.
static Func<string, bool> AllowedOrigins(IConfiguration config)
{
    string[] origins = (config["Cors:Origins"] ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
    Regex? pattern = string.IsNullOrEmpty(config["Cors:OriginPattern"])
        ? null
        : new Regex($"^(?:{config["Cors:OriginPattern"]})$", RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(50));
    return origin => origins.Contains(origin, StringComparer.Ordinal) || (pattern?.IsMatch(origin) ?? false);
}

public partial class Program;