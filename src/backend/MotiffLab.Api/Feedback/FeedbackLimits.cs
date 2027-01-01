using System.Net;
using System.Net.Sockets;
using System.Threading.RateLimiting;

namespace MotiffLab.Api.Feedback;

/// <summary>
/// The door of «Написать нам», which asks no sign-in (0055): how many requests one network address may make, and how many are
/// read at once, so a flood of pictures leaves the API its memory for the musicians' pieces. Addresses are counted in memory
/// and never written anywhere.
/// </summary>
internal sealed class FeedbackLimits : IDisposable
{
    /// <summary>A school's musicians can share one address, and a message may need several tries.</summary>
    public const int RequestsFromAnAddress = 20;

    public const int RequestsAtOnce = 8;

    private static readonly TimeSpan s_window = TimeSpan.FromHours(6);

    private readonly PartitionedRateLimiter<HttpContext> _limiter = PartitionedRateLimiter.CreateChained(
        PartitionedRateLimiter.Create<HttpContext, string>(static http => RateLimitPartition.GetFixedWindowLimiter(
            AddressOf(http.Connection.RemoteIpAddress),
            static _ => new FixedWindowRateLimiterOptions { PermitLimit = RequestsFromAnAddress, Window = s_window })),
        PartitionedRateLimiter.Create<HttpContext, string>(static _ => RateLimitPartition.GetConcurrencyLimiter(
            "",
            static _ => new ConcurrencyLimiterOptions { PermitLimit = RequestsAtOnce })));

    /// <summary>A place inside until it is disposed; not acquired when the door is closed to this request.</summary>
    public RateLimitLease Enter(HttpContext http) => _limiter.AttemptAcquire(http);

    public void Dispose() => _limiter.Dispose();

    /// <summary>The address a request is counted under. A home or a phone holds a whole /64 of IPv6, so its first half is the one that counts.</summary>
    internal static string AddressOf(IPAddress? address) => address switch
    {
        null => "",
        { IsIPv4MappedToIPv6: true } => address.MapToIPv4().ToString(),
        { AddressFamily: AddressFamily.InterNetworkV6 } => Convert.ToHexString(address.GetAddressBytes().AsSpan(0, 8)),
        _ => address.ToString(),
    };
}