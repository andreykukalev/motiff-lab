// What the always-on servers stand on (docs/architecture/adr/0050-servers-on-app-service.md): two App Service plans and
// the storage of the scan server's jobs. Deployed by Andrei with infra/azure/app-service.ps1, never by a workflow, because
// a plan is billed by the hour from the moment it exists, whether or not anything runs on it. The API and Scan server
// workflows then deploy api-app.bicep and scan-app.bicep onto the plans.
// Two plans, not one: a page being read takes every core of its plan for minutes, and the API must answer meanwhile.
// The identities the servers sign in as are those of the Container Apps (dev-env.bicep).
//
// Costs, Poland Central, 2026-12-31, without VAT: B1 $13.15 and B3 $52.60 a month.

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

@description('Size of the scan server\'s plan: four cores, one for each engine that reads a page.')
param scanSku string = 'B3'

param tags object = {
  app: 'motiff-lab'
}

var suffix = branch == 'develop' ? '-dev' : ''
var branchTags = branch == 'develop' ? union(tags, { env: 'develop' }) : tags

resource apiPlan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'asp-motifflab-api${suffix}'
  location: location
  tags: union(branchTags, { service: 'api' })
  kind: 'linux'
  sku: {
    name: apiSku
    capacity: 1
  }
  properties: {
    reserved: true // Linux
  }
}

resource scanPlan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'asp-motifflab-scan${suffix}'
  location: location
  tags: union(branchTags, { service: 'scan' })
  kind: 'linux'
  sku: {
    name: scanSku
    capacity: 1
  }
  properties: {
    reserved: true // Linux
  }
}

resource scanIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-motifflab-scan${suffix}'
}

// scan-app.bicep finds the account by the same name.
module jobs 'scan-jobs.bicep' = {
  name: 'scan-app-jobs'
  params: {
    location: location
    tags: union(branchTags, { service: 'scan' })
    storageName: 'stmlscanas${uniqueString(resourceGroup().id)}'
    identityId: scanIdentity.id
    principalId: scanIdentity.properties.principalId
  }
}

// api-app.bicep's and scan-app.bicep's names: App Service gives an app <name>.azurewebsites.net.
output apiUrl string = 'https://app-motifflab-api${suffix}.azurewebsites.net'
output scanUrl string = 'https://app-motifflab-scan${suffix}.azurewebsites.net'
