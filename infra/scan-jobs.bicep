// The storage of a scan server's jobs (docs/architecture/adr/0035-scan-jobs-four-engines.md, sections 3 and 4) and the
// server's roles on it: a module of scan-base.bicep (the server in Container Apps) and app-service.bicep (the one in App
// Service), each with an account of its own, so that neither server reads the other's jobs.
//
// Costs: an LRS account, one queue and one container; a job's blobs live a day at most, so the bill is its transactions,
// cents a month.

targetScope = 'resourceGroup'

param location string

param tags object

@description('Name of the storage account, unique in Azure.')
param storageName string

@description('Resource id of the scan server\'s identity.')
param identityId string

@description('Principal id of the scan server\'s identity.')
param principalId string

// scan.bicep and scan-app.bicep name the same queue and container.
var queueName = 'scan-units'
var containerName = 'scan-jobs'
var queueDataContributor = '974c5e8b-45b9-4653-ba55-5f855dd0fb88' // Storage Queue Data Contributor
var blobDataContributor = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe' // Storage Blob Data Contributor

// Signed in only (no shared key, no public blobs), over TLS 1.2.
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource queueService 'Microsoft.Storage/storageAccounts/queueServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

// The units' messages: references to a job, a page and an engine, never the music (claim check).
resource queue 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01' = {
  parent: queueService
  name: queueName
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

// The jobs' pages, units' states and readings (jobs/<id>/…), and the engines' measured seconds (engines/…).
resource container 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}

// The 24-hour rule is the server's: its supervisor deletes a job a day after it was made at the latest. This rule
// is the storage's own backstop, for a job left behind while no copy of the server ran: a job's blob is deleted once
// it has not been written for a day (Azure runs lifecycle rules about once a day, so it may take a day more).
resource lifecycle 'Microsoft.Storage/storageAccounts/managementPolicies@2023-05-01' = {
  parent: storage
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'delete-scan-jobs-after-a-day'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: [
                'blockBlob'
              ]
              prefixMatch: [
                '${containerName}/jobs/'
              ]
            }
            actions: {
              baseBlob: {
                delete: {
                  daysAfterModificationGreaterThan: 1
                }
              }
            }
          }
        }
      ]
    }
  }
}

// Each role only on what it is for: the queue, and the container.
resource queueRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: queue
  name: guid(queue.id, identityId, queueDataContributor)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', queueDataContributor)
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}

resource blobRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: container
  name: guid(container.id, identityId, blobDataContributor)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataContributor)
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}
