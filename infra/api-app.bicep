// The Motiff Lab API (src/backend/MotiffLab.Api, decision record 0014) in App Service, always on (0050): the code runs on
// Azure's own .NET image, which Microsoft keeps patched, so there is no container of ours. Deployed by the API workflow
// (.github/workflows/api.yml), which then uploads the published code; the plan is app-service.bicep's.
// It signs in to Cosmos DB as id-motifflab-api, as the Container App does (api.bicep).
// No CORS settings: only the iPad calls it, and a native app sends no origin; the archived web keeps the Container App.

targetScope = 'resourceGroup'

@description('External ID authority, https://<tenant>.ciamlogin.com/<tenant id>/v2.0.')
param authAuthority string

@description('Client id of the Motiff Lab API app registration, the audience of the players\' tokens.')
param authAudience string

@description('Endpoint of the branch\'s Cosmos DB account (COSMOS_ENDPOINT or COSMOS_ENDPOINT_DEV).')
param cosmosEndpoint string

param location string = 'polandcentral'

@description('Which branch this deploys: main (rg-motifflab) or develop (rg-motifflab-dev, names ending in -dev).')
@allowed([
  'main'
  'develop'
])
param branch string = 'develop'

// The assistant's relay (0028): all empty, the API answers "not configured" and calls no model (as in api.bicep).
@description('The model provider whose adapter the API uses (Assistant:Provider); empty for none.')
param assistantProvider string = ''

@description('The provider\'s model or deployment name (Assistant:Model).')
param assistantModel string = ''

@description('The provider\'s cheaper model or deployment, which answers after the month\'s strong answers (Assistant:SimpleModel, 0053); empty for none.')
param assistantSimpleModel string = ''

@description('The provider\'s endpoint, when it needs one (Assistant:Endpoint).')
param assistantEndpoint string = ''

@description('The object ids of the accounts allowed to use the assistant, comma-separated (Assistant:Allowed); empty lets nobody in.')
param assistantAllowed string = ''

@secure()
@description('The provider\'s API key (Assistant:Key), from the GitHub secret ASSISTANT_API_KEY; empty for none. App Service keeps app settings encrypted.')
param assistantKey string = ''

// The support mailbox of «Написать нам» (0055): while the address, the server or the password is empty, the API answers
// "not configured" and sends nothing.
@description('The address of the support mailbox (Feedback:To).')
param feedbackTo string = ''

@description('The mail server that takes its letters, on port 587 with STARTTLS (Feedback:Host).')
param feedbackHost string = ''

@secure()
@description('The mailbox\'s password for apps (Feedback:Password), from the GitHub secret FEEDBACK_PASSWORD; empty for none.')
param feedbackPassword string = ''

param tags object = {
  app: 'motiff-lab'
  service: 'api'
}

var suffix = branch == 'develop' ? '-dev' : ''
var appTags = branch == 'develop' ? union(tags, { env: 'develop' }) : tags

resource plan 'Microsoft.Web/serverfarms@2024-11-01' existing = {
  name: 'asp-motifflab-api${suffix}'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-motifflab-api${suffix}'
}

var settings = {
  Auth__Authority: authAuthority
  Auth__Audience: authAudience
  Cosmos__Endpoint: cosmosEndpoint
  AZURE_CLIENT_ID: identity.properties.clientId // DefaultAzureCredential signs in as this identity
  Assistant__Provider: assistantProvider
  Assistant__Model: assistantModel
  Assistant__SimpleModel: assistantSimpleModel
  Assistant__Endpoint: assistantEndpoint
  Assistant__Allowed: assistantAllowed
  Assistant__Key: assistantKey
  ASPNETCORE_FORWARDEDHEADERS_ENABLED: 'true' // the sender's address from App Service's front end, which the limits of 0055 count by
  Feedback__To: feedbackTo
  Feedback__Host: feedbackHost
  Feedback__Password: feedbackPassword
  WEBSITE_RUN_FROM_PACKAGE: '1' // the uploaded zip is mounted whole, so a deploy never leaves half of the old files
}

resource api 'Microsoft.Web/sites@2024-11-01' = {
  name: 'app-motifflab-api${suffix}'
  location: location
  tags: appTags
  kind: 'app,linux'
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
      linuxFxVersion: 'DOTNETCORE|10.0'
      appCommandLine: 'dotnet MotiffLab.Api.dll'
      alwaysOn: true
      healthCheckPath: '/health'
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      // Only the settings given, so an empty one leaves the API's default.
      appSettings: map(filter(items(settings), setting => !empty(setting.value)), setting => {
        name: setting.key
        value: setting.value
      })
    }
  }

  // Deploys sign in as the workflow's identity; the site's own user names and passwords stay off.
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

output name string = api.name
output url string = 'https://${api.properties.defaultHostName}'
