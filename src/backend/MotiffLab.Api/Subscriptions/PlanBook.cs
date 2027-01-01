using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Subscriptions;

/// <summary>
/// The plan in force for a request (0053, section 3): by the roles in the token, for a tester by their choice, and for the
/// rest by the subscription kept here.
/// </summary>
internal sealed class PlanBook(SubscriptionBook subscriptions, TimeProvider clock)
{
    /// <exception cref="RecordUnavailableException">The plan depends on a subscription that could not be read.</exception>
    public async Task<PlanState> OfAsync(HttpContext http, CancellationToken cancel)
    {
        PlanState byRole = Player.Plan(http);
        return IsSettled(byRole) ? byRole : With(byRole, await subscriptions.OfAsync(Player.Id(http.User), cancel));
    }

    /// <exception cref="RecordUnavailableException">The plan depends on a subscription that could not be read.</exception>
    public async Task<bool> AllowsAsync(ProFeature feature, HttpContext http, CancellationToken cancel) => (await OfAsync(http, cancel)).Allows(feature);

    /// <summary>The plan with the subscription to show beside it; null when there never was one or, where the plan does not depend on it, it could not be read.</summary>
    /// <exception cref="RecordUnavailableException">The plan depends on a subscription that could not be read.</exception>
    public async Task<(PlanState Plan, Subscription? Subscription)> ShownAsync(HttpContext http, CancellationToken cancel)
    {
        PlanState byRole = Player.Plan(http);
        try
        {
            Subscription? subscription = await subscriptions.OfAsync(Player.Id(http.User), cancel);
            return (IsSettled(byRole) ? byRole : With(byRole, subscription), subscription);
        }
        catch (RecordUnavailableException) when (IsSettled(byRole))
        {
            return (byRole, null);
        }
    }

    private static bool IsSettled(PlanState byRole) => byRole.Plan == Plan.Pro || byRole.Chosen is not null;

    private PlanState With(PlanState byRole, Subscription? subscription) =>
        subscription?.IsPro(clock.GetUtcNow()) == true ? byRole with { Plan = Plan.Pro } : byRole;
}