using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>Takes a letter to the support mailbox; returns once the mail server has accepted it, and throws otherwise.</summary>
internal interface IFeedbackMail
{
    Task SendAsync(MimeMessage letter, CancellationToken cancel);
}