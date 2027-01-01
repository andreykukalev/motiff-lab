using Microsoft.Extensions.DependencyInjection;

using MotiffLab.Api.Subscriptions;
using MotiffLab.Api.Tests.Subscriptions;

namespace MotiffLab.Api.Tests;

internal static class InMemoryStores
{
    /// <summary>Everything the API keeps, without Cosmos DB.</summary>
    public static IServiceCollection AddInMemoryStores(this IServiceCollection services) => services
        .AddSingleton<IProjectStore, InMemoryProjectStore>()
        .AddSingleton<IUsageStore, InMemoryUsageStore>()
        .AddSingleton<ISubscriptionStore, InMemorySubscriptionStore>();
}