using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.WebUtilities;

using MotiffLab.Api.Subscriptions;

namespace MotiffLab.Api.Tests.Subscriptions;

/// <summary>An App Store of the tests' own: a root, an issuer and a signing certificate with Apple's marks, and what it signs.</summary>
internal sealed class TestAppStore
{
    public const string Bundle = "com.andreykukalev.motifflab";

    private readonly ECDsa _key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
    private readonly string[] _chain;

    /// <param name="leafMark">Another mark than Apple's makes a certificate Apple gives for something else.</param>
    public TestAppStore(string leafMark = AppleSignature.LeafMark, string issuerMark = AppleSignature.IssuerMark)
    {
        using ECDsa rootKey = ECDsa.Create(ECCurve.NamedCurves.nistP384), issuerKey = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        DateTimeOffset from = Now.AddYears(-1), to = Now.AddYears(1);
        Root = Request("CN=Test root", rootKey, authority: true).CreateSelfSigned(from.AddDays(-2), to.AddDays(2));
        using X509Certificate2 issuer = Request("CN=Test issuer", issuerKey, authority: true, issuerMark).Create(Root, from.AddDays(-1), to.AddDays(1), [1]).CopyWithPrivateKey(issuerKey);
        using X509Certificate2 leaf = Request("CN=Test App Store", _key, authority: false, leafMark).Create(issuer, from, to, [2]);
        _chain = [.. new[] { leaf, issuer, Root }.Select(static one => Convert.ToBase64String(one.Export(X509ContentType.Cert)))];
    }

    public static DateTimeOffset Now { get; } = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());

    public X509Certificate2 Root { get; }

    /// <summary>A transaction of a month that began now; <paramref name="with"/> changes its fields, null leaves one out.</summary>
    public string Transaction(Dictionary<string, object?>? with = null) => Sign(new()
    {
        ["originalTransactionId"] = "1000",
        ["bundleId"] = Bundle,
        ["environment"] = "Sandbox",
        ["productId"] = "pro.month",
        ["type"] = "Auto-Renewable Subscription",
        ["inAppOwnershipType"] = "PURCHASED",
        ["originalPurchaseDate"] = Ms(Now),
        ["purchaseDate"] = Ms(Now),
        ["expiresDate"] = Ms(Now.AddMonths(1)),
        ["signedDate"] = Ms(Now),
    }, with);

    public string Renewal(Dictionary<string, object?>? with = null) => Sign(new()
    {
        ["originalTransactionId"] = "1000",
        ["environment"] = "Sandbox",
        ["autoRenewStatus"] = 1,
        ["signedDate"] = Ms(Now),
    }, with);

    public string Notice(string transaction, string renewal) => Sign(new()
    {
        ["notificationType"] = "DID_RENEW",
        ["data"] = new { bundleId = Bundle, environment = "Sandbox", signedTransactionInfo = transaction, signedRenewalInfo = renewal },
        ["signedDate"] = Ms(Now),
    });

    public string Sign(Dictionary<string, object?> payload, Dictionary<string, object?>? with = null, string alg = "ES256")
    {
        foreach ((string name, object? value) in with ?? [])
        {
            payload[name] = value;
        }

        string text = $"{Part(new { alg, x5c = _chain })}.{Part(payload.Where(static field => field.Value is not null).ToDictionary())}";
        return $"{text}.{WebEncoders.Base64UrlEncode(_key.SignData(Encoding.ASCII.GetBytes(text), HashAlgorithmName.SHA256))}";
    }

    public static long Ms(DateTimeOffset moment) => moment.ToUnixTimeMilliseconds();

    private static string Part(object json) => WebEncoders.Base64UrlEncode(JsonSerializer.SerializeToUtf8Bytes(json));

    private static CertificateRequest Request(string name, ECDsa key, bool authority, string? mark = null)
    {
        var request = new CertificateRequest(name, key, HashAlgorithmName.SHA256);
        request.CertificateExtensions.Add(new X509BasicConstraintsExtension(authority, false, 0, critical: true));
        if (mark is not null)
        {
            request.CertificateExtensions.Add(new X509Extension(mark, [5, 0], critical: false));
        }

        return request;
    }
}