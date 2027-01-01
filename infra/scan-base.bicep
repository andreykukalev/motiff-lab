// What the hosted scan server stands on (docs/architecture/adr/0035-scan-jobs-four-engines.md, sections 3 and 4), made
// once by Andrei, before the server's first deploy from scan.bicep: its own Container Apps environment, its identity,
// the storage account of its scan jobs and the identity's roles on that storage. Here and not in scan.bicep because the
// Scan server workflow signs in as a Contributor, which may not give roles (Microsoft.Authorization/roleAssignments).
// main: `az deployment group create --resource-group rg-motifflab --template-file infra/scan-base.bicep`, run by
// infra/azure/setup.ps1; develop: dev-env.bicep deploys it as a module (infra/README.md, "Scan jobs").
//
// The environment uses workload profiles with only the Consumption profile, which gives an app up to 4 vCPU and 8 GiB
// and images up to 8 GB; a Consumption-only environment (cae-motifflab, the API's) stops at 2 vCPU and 4 GiB. Without
// a dedicated profile there is no plan management charge, and on Azure's own network no load balancer of ours: the
// environment costs nothing by itself, the app is billed per second while it runs.

targetScope = 'resourceGroup'

// Poland Central, next to the API and the database; an EU region either way.
param location string = 'polandcentral'

@description('Which branch this is for: main (rg-motifflab) or develop (rg-motifflab-dev, names ending in -dev).')
@allowed([
  'main'
  'develop'
])
param branch string = 'main'

param tags object = {
  app: 'motiff-lab'
  service: 'scan'
}

var suffix = branch == 'develop' ? '-dev' : ''
var branchTags = branch == 'develop' ? union(tags, { env: 'develop' }) : tags

// No appLogsConfiguration: no Log Analytics bill. No VNet: Azure's own network.
resource environment 'Microsoft.App/managedEnvironments@2025-07-01' = {
  name: 'cae-motifflab-scan${suffix}'
  location: location
  tags: branchTags
  properties: {
    zoneRedundant: false
    workloadProfiles: [
      {
        name: 'Consumption'
        workloadProfileType: 'Consumption'
      }
    ]
  }
}

// The scan server signs in to its storage as this identity (ManagedIdentityCredential with AZURE_CLIENT_ID), and its
// queue scale rule reads the queue's length as it too, so no key exists anywhere.
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-motifflab-scan${suffix}'
  location: location
  tags: branchTags
}

// The storage of the scan jobs, with the identity's roles on it.
module jobs 'scan-jobs.bicep' = {
  name: 'scan-jobs'
  params: {
    location: location
    tags: branchTags
    storageName: 'stmlscan${uniqueString(resourceGroup().id)}'
    identityId: identity.id
    principalId: identity.properties.principalId
  }
}

// Container Apps with external ingress get <app name>.<default domain>.
output scanUrl string = 'https://ca-motifflab-scan${suffix}.${environment.properties.defaultDomain}'
