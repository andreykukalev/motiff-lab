// What the always-on API stands on (docs/architecture/adr/0050-api-on-app-service.md): one App Service plan. Deployed by
// Andrei with infra/azure/app-service.ps1, never by a workflow, because a plan is billed by the hour from the moment it
// exists, whether or not anything runs on it. The API workflow then deploys api-app.bicep onto the plan.
// Costs, Poland Central, 2026-12-31, without VAT: B1 $13.15 a month.

targetScope = 'resourceGroup'

param location string = resourceGroup().location

@description('Which branch this is for: main (rg-motifflab) or develop (rg-motifflab-dev, names ending in -dev).')
@allowed([
  'main'
  'develop'
])
param branch string = 'develop'

@description('Size of the API\'s plan. Always On needs Basic at least.')
param apiSku string = 'B1'

param tags object = {
  app: 'motiff-lab'
}

var suffix = branch == 'develop' ? '-dev' : ''
var branchTags = union(tags, { service: 'api' }, branch == 'develop' ? { env: 'develop' } : {})

resource apiPlan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'asp-motifflab-api${suffix}'
  location: location
  tags: branchTags
  kind: 'linux'
  sku: {
    name: apiSku
    capacity: 1
  }
  properties: {
    reserved: true // Linux
  }
}

// api-app.bicep's name: App Service gives an app <name>.azurewebsites.net.
output apiUrl string = 'https://app-motifflab-api${suffix}.azurewebsites.net'
