// The spending notice for the subscription (docs/architecture/adr/0050-servers-on-app-service.md): e-mails when a month's
// spending reaches 80 % and 100 % of the Visual Studio credit, and when it is forecast to. It counts everything in the
// subscription, other projects included, because the credit is one for all and every resource stops when it is spent. It
// only sends mail; it stops nothing. Created once by infra/azure/app-service.ps1.

targetScope = 'subscription'

@description('A month\'s limit in the subscription\'s currency.')
param amount int = 150

@description('Who gets the e-mails.')
param contactEmail string

@description('First day of the month the budget starts in.')
param startDate string = utcNow('yyyy-MM-01')

var toOwner = {
  enabled: true
  operator: 'GreaterThanOrEqualTo'
  contactEmails: [
    contactEmail
  ]
}

resource budget 'Microsoft.Consumption/budgets@2023-11-01' = {
  name: 'motifflab-credit'
  properties: {
    category: 'Cost'
    amount: amount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: startDate
    }
    notifications: {
      spent80: union(toOwner, { threshold: 80, thresholdType: 'Actual' })
      spent100: union(toOwner, { threshold: 100, thresholdType: 'Actual' })
      forecast100: union(toOwner, { threshold: 100, thresholdType: 'Forecasted' })
    }
  }
}
