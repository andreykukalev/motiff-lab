// The hosted scan server (decision records 0014 and 0035) in App Service, always on (0050): the same image as in Container
// Apps (scan.bicep), one copy on a plan of its own with four cores, so a page's four engines read it side by side and a
// second page waits for the first. Deployed by the Scan server workflow (.github/workflows/scan-server.yml) after it
// publishes the image; the plan and the storage of its jobs are app-service.bicep's.
//
// Measured on 2026-12-31 with this image held to 4 cores and 6 GiB: the probe's page took 93 s and at most 3.3 GiB, 0.2 GiB
// at rest; the plan has 7 GB. The image is 4.8 GB unpacked, of the 15 GB a plan's machine keeps images in.

targetScope = 'resourceGroup'

@description('Container image of the scan server, for example ghcr.io/andreykukalev/motiff-omr:<commit>.')
param image string

param location string = 'polandcentral'

@description('Which branch this deploys: main (rg-motifflab) or develop (rg-motifflab-dev, names ending in -dev).')
@allowed([
  'main'
  'develop'
])
param branch string = 'develop'

@description('Pages a PDF sent to /recognise may have. App Service ends a request after 230 s, and a page takes up to 40 s.')
param maxPages int = 4

@description('External ID authority, https://<tenant>.ciamlogin.com/<tenant id>/v2.0.')
param authAuthority string

@description('Client id of the Motiff Lab API app registration, the audience of the players\' tokens.')
param authAudience string

@secure()
@description('The probe key (PROBE_KEY), from the GitHub secret SCAN_PROBE_KEY; empty for none. App Service keeps app settings encrypted.')
param probeKey string = ''

param tags object = {
  app: 'motiff-lab'
  service: 'scan'
}

var suffix = branch == 'develop' ? '-dev' : ''
var appTags = branch == 'develop' ? union(tags, { env: 'develop' }) : tags

resource plan 'Microsoft.Web/serverfarms@2024-11-01' existing = {
  name: 'asp-motifflab-scan${suffix}'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-motifflab-scan${suffix}'
}

// Made by app-service.bicep, under the same name.
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: 'stmlscanas${uniqueString(resourceGroup().id)}'
}

var settings = {
  ALLOWED_ORIGINS: 'none' // no web page may call it: the iPad sends no origin, and the server's own default is any page
  MAX_PAGES: string(maxPages)
  AUTH_AUTHORITY: authAuthority
  AUTH_AUDIENCE: authAudience
  JOBS_STORAGE_ACCOUNT: storage.name
  JOBS_QUEUE: 'scan-units'
  JOBS_CONTAINER: 'scan-jobs'
  AZURE_CLIENT_ID: identity.properties.clientId
  PROBE_KEY: probeKey
  DOCKER_REGISTRY_SERVER_URL: 'https://ghcr.io' // the package is public, so no user name or password
  WEBSITES_PORT: '8000'
  WEBSITES_ENABLE_APP_SERVICE_STORAGE: 'false' // nothing is kept on the machine: the jobs lie in the storage account
  WEBSITES_CONTAINER_START_TIME_LIMIT: '900' // the first start on a machine unpacks the whole image
}

resource scan 'Microsoft.Web/sites@2024-11-01' = {
  name: 'app-motifflab-scan${suffix}'
  location: location
  tags: appTags
  kind: 'app,linux,container'
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    clientAffinityEnabled: false
    siteConfig: {
      linuxFxVersion: 'DOCKER|${image}'
      alwaysOn: true
      healthCheckPath: '/health'
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      // Without a probe key the server has no probe.
      appSettings: map(filter(items(settings), setting => !empty(setting.value)), setting => {
        name: setting.key
        value: setting.value
      })
    }
  }

  // The site's own user names and passwords stay off.
  resource ftpPasswords 'basicPublishingCredentialsPolicies' = {
    name: 'ftp'
    properties: {
      allow: false
    }
  }

  resource deployPasswords 'basicPublishingCredentialsPolicies' = {
    name: 'scm'
    properties: {
      allow: false
    }
  }
}

output url string = 'https://${scan.properties.defaultHostName}'
