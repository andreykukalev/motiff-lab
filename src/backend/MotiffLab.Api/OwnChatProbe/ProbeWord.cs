using System.Security.Cryptography;
using System.Text;

namespace MotiffLab.Api.OwnChatProbe;

/// <summary>
/// The secret word in the probe's address, so that a stranger neither writes what the tester's chat reads nor spoils the checks.
/// The repository is public: it holds the word's SHA-256 alone, and the word is told to the tester.
/// </summary>
internal sealed class ProbeWord(IConfiguration config) : IRouteConstraint
{
    public const string Name = "probeWord";
    public const string HashSetting = "OwnChatProbe:WordHash";

    private const string Hash = "861be82f324954b50429a9af701c108bec221362dc51d01eb6a90c5eabe36151";

    private readonly byte[] _hash = Convert.FromHexString(config[HashSetting] ?? Hash);

    public bool Match(HttpContext? httpContext, IRouter? route, string routeKey, RouteValueDictionary values, RouteDirection routeDirection) =>
        values[routeKey] is string word && SHA256.HashData(Encoding.UTF8.GetBytes(word)).AsSpan().SequenceEqual(_hash);
}