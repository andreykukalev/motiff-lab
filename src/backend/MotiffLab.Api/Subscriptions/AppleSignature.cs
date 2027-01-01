using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.WebUtilities;

namespace MotiffLab.Api.Subscriptions;

/// <summary>
/// Reads what the App Store signs: a compact JWS whose header carries its certificates. It holds only when they lead to
/// Apple's root, which comes with the API (https://www.apple.com/certificateauthority/), and carry the marks Apple gives to
/// the App Store's signing certificate and its issuer. The same checks as Apple's own server libraries make offline.
/// </summary>
/// <param name="root">Apple Root CA - G3; the tests have their own.</param>
internal sealed class AppleSignature(X509Certificate2 root)
{
    /// <summary>The extension only the App Store's signing certificates have, and the one of their issuer.</summary>
    public const string LeafMark = "1.2.840.113635.100.6.11.1";
    public const string IssuerMark = "1.2.840.113635.100.6.2.1";

    private const int Certificates = 3;

    public static AppleSignature Apples()
    {
        using Stream file = typeof(AppleSignature).Assembly.GetManifestResourceStream("apple-root-ca-g3.cer")!;
        using var bytes = new MemoryStream();
        file.CopyTo(bytes);
        return new AppleSignature(X509CertificateLoader.LoadCertificate(bytes.ToArray()));
    }

    /// <summary>What was signed, or null when it was not by the App Store.</summary>
    public JsonElement? Read(string? signed)
    {
        string[] parts = (signed ?? "").Split('.');
        if (parts.Length != 3)
        {
            return null;
        }

        try
        {
            using JsonDocument header = JsonDocument.Parse(WebEncoders.Base64UrlDecode(parts[0]));
            using JsonDocument payload = JsonDocument.Parse(WebEncoders.Base64UrlDecode(parts[1]));
            return header.RootElement.GetProperty("alg").GetString() == "ES256"
                && IsSigned($"{parts[0]}.{parts[1]}", WebEncoders.Base64UrlDecode(parts[2]), header.RootElement, SignedAt(payload.RootElement))
                ? payload.RootElement.Clone()
                : null;
        }
        catch (Exception error) when (error is JsonException or FormatException or KeyNotFoundException or InvalidOperationException or CryptographicException or ArgumentException)
        {
            return null;
        }
    }

    /// <summary>When the App Store signed it: every payload says so.</summary>
    public static DateTimeOffset SignedAt(JsonElement payload) => DateTimeOffset.FromUnixTimeMilliseconds(payload.GetProperty("signedDate").GetInt64());

    private bool IsSigned(string text, byte[] signature, JsonElement header, DateTimeOffset at)
    {
        X509Certificate2[] sent = [.. header.GetProperty("x5c").EnumerateArray().Take(Certificates + 1).Select(static one => X509CertificateLoader.LoadCertificate(one.GetBytesFromBase64()))];
        try
        {
            if (sent.Length != Certificates || !LeadsToRoot(sent[0], sent[1], at))
            {
                return false;
            }

            using ECDsa? key = sent[0].GetECDsaPublicKey();
            return key?.VerifyData(Encoding.ASCII.GetBytes(text), signature, HashAlgorithmName.SHA256, DSASignatureFormat.IeeeP1363FixedFieldConcatenation) == true;
        }
        finally
        {
            Array.ForEach(sent, static one => one.Dispose());
        }
    }

    /// <summary>The third certificate sent is the root's copy, which proves nothing: only the one that came with the API is trusted.</summary>
    private bool LeadsToRoot(X509Certificate2 leaf, X509Certificate2 issuer, DateTimeOffset at)
    {
        using var chain = new X509Chain();
        chain.ChainPolicy.TrustMode = X509ChainTrustMode.CustomRootTrust;
        chain.ChainPolicy.CustomTrustStore.Add(root);
        chain.ChainPolicy.ExtraStore.Add(issuer);
        chain.ChainPolicy.DisableCertificateDownloads = true;
        chain.ChainPolicy.RevocationMode = X509RevocationMode.NoCheck;
        chain.ChainPolicy.VerificationTime = at.UtcDateTime;
        return chain.Build(leaf)
            && chain.ChainElements.Count == Certificates
            && Has(chain.ChainElements[0].Certificate, LeafMark)
            && Has(chain.ChainElements[1].Certificate, IssuerMark);
    }

    private static bool Has(X509Certificate2 certificate, string mark) => certificate.Extensions.Any(extension => extension.Oid?.Value == mark);
}