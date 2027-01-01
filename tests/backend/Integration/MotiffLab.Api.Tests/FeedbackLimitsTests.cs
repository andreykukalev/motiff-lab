using System.Net;
using System.Text;

using Microsoft.Extensions.Logging.Abstractions;

using MimeKit;

using MotiffLab.Api.Feedback;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The open door of «Написать нам» (0055, section 4): a flood stops at the address it comes from and at the mailbox's day.
/// </summary>
public sealed class FeedbackLimitsTests
{
    [Fact]
    public async Task The_mailbox_gets_no_more_than_a_days_letters_and_the_next_day_more()
    {
        var clock = new Clock();
        var mail = new FakeMail { Broken = true };
        var options = new FeedbackOptions(MailboxAddress.Parse("support@motiff.example"), "mail.motiff.example", FeedbackOptions.DefaultPort, "secret");
        var post = new FeedbackPost(options, mail, clock, NullLogger<FeedbackPost>.Instance);
        Task<FeedbackOutcome> Send() => post.SendAsync(FeedbackMessage.Read(Encoding.UTF8.GetBytes(FeedbackApi.Message())).Message!);

        // One that did not go takes no place among them.
        Assert.Equal(FeedbackOutcome.Failed, await Send());
        mail.Broken = false;
        for (int sent = 0; sent < FeedbackPost.LettersADay; sent++)
        {
            Assert.Equal(FeedbackOutcome.Sent, await Send());
        }

        Assert.Equal(FeedbackOutcome.Full, await Send());
        clock.Now += TimeSpan.FromDays(1);
        Assert.Equal(FeedbackOutcome.Sent, await Send());
    }

    [Fact]
    public async Task One_address_is_stopped_after_its_share_and_another_still_writes()
    {
        await using var api = new FeedbackApi();
        for (int sent = 0; sent < FeedbackLimits.RequestsFromAnAddress; sent++)
        {
            Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message(), "203.0.113.7:4711")).Status);
        }

        // The front end adds the real address last: what the sender wrote before it does not count.
        Assert.Equal((HttpStatusCode.TooManyRequests, "limit"), await api.SendAsync(FeedbackApi.Message(), "198.51.100.1, 203.0.113.7:4712"));
        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message(), "198.51.100.1:80")).Status);
    }

    [Fact]
    public void A_homes_whole_network_of_addresses_counts_as_one()
    {
        Assert.Equal(FeedbackLimits.AddressOf(IPAddress.Parse("2001:db8:1:2::1")), FeedbackLimits.AddressOf(IPAddress.Parse("2001:db8:1:2:ffff::9")));
        Assert.NotEqual(FeedbackLimits.AddressOf(IPAddress.Parse("2001:db8:1:2::1")), FeedbackLimits.AddressOf(IPAddress.Parse("2001:db8:1:3::1")));
        Assert.Equal("203.0.113.7", FeedbackLimits.AddressOf(IPAddress.Parse("::ffff:203.0.113.7")));
    }

    private sealed class Clock : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = DateTimeOffset.UnixEpoch;

        public override DateTimeOffset GetUtcNow() => Now;
    }
}