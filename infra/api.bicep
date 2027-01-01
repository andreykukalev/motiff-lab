// The Motiff Lab API (src/backend/MotiffLab.Api, decision record 0014): a signed-in player's projects in Cosmos DB.
// Deployed by .github/workflows/api.yml after it publishes the image, into its Consumption-only environment, which
// it shared with the scan server until that moved to its own (scan-base.bicep, version 1.3).
// It reaches Cosmos DB as id-motifflab-api, which infra/azure/setup.ps1 allows into the motifflab
// database only; no account key is used.
// The same file deploys develop's API (branch 'develop'): ca-motifflab-api-dev in rg-motifflab-dev, as
// id-motifflab-api-dev, which infra/dev-env.bicep allows into that group's own database only.

targetScope = 'resourceGroup'

@description('Container image of the API, for example ghcr.io/andreykukalev/motiff-api:<commit>.')
param image string

@description('External ID authority, https://<tenant>.ciamlogin.com/<tenant id>/v2.0.')
param authAuthority string

@description('Client id of the Motiff Lab API app registration, the audience of the players\' tokens.')
param authAudience string

@description('Endpoint of the branch\'s Cosmos DB account, https://<account>.documents.azure.com:443/ (COSMOS_ENDPOINT or COSMOS_ENDPOINT_DEV).')
param cosmosEndpoint string

param location string = 'polandcentral'

@description('Which branch this deploys: main (rg-motifflab) or develop (rg-motifflab-dev, names ending in -dev).')
@allowed([
  'main'
  'develop'
])
param branch string = 'main'

// The workflow passes the WEB_HOST repository variable, which infra/azure/setup.ps1 sets from swa-motifflab in this group.
@description('Host name of the web app: swa-motifflab\'s default host name.')
param webHost string = 'nice-smoke-0169fb403.6.azurestaticapps.net'

// The assistant's relay (decision record 0028, src/backend/MotiffLab.Api/Assistant). All empty by default: the API then answers
// "not configured" and calls no model. The key is a Container App secret, never a plain setting.
@description('The model provider whose adapter the API uses (Assistant:Provider); empty for none.')
param assistantProvider string = ''

@description('The provider\'s model or deployment name (Assistant:Model).')
param assistantModel string = ''

@description('The provider\'s endpoint, when it needs one (Assistant:Endpoint).')
param assistantEndpoint string = ''

@description('The object ids of the accounts allowed to use the assistant, comma-separated (Assistant:Allowed); empty lets nobody in.')
param assistantAllowed string = ''

@secure()
@description('The provider\'s API key (Assistant:Key), from the GitHub secret ASSISTANT_API_KEY; empty for none.')
param assistantKey string = ''

// The support mailbox of «Написать нам» (decision record 0055), as in api-app.bicep; the password is a Container App secret.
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

// A Consumption-only environment on Azure's own network costs nothing by itself (no load balancer), and no Log
// Analytics workspace is attached. develop's, cae-motifflab-dev, dev-env.bicep made with the same properties.
resource environment 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-motifflab${suffix}'
  location: location
  tags: appTags
  properties: {
    zoneRedundant: false
  }
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-motifflab-api${suffix}'
}

// The web app, its pull request previews and the web test site (see scan.bicep), on both branches.
var siteHost = split(webHost, '.')

var assistantSecrets = empty(assistantKey) ? [] : [
  {
    name: 'assistant-key'
    value: assistantKey
  }
]

// Only the settings given, so the defaults leave the app as it was.
var assistantEnv = concat(filter([
  {
    name: 'Assistant__Provider'
    value: assistantProvider
  }
  {
    name: 'Assistant__Model'
    value: assistantModel
  }
  {
    name: 'Assistant__Endpoint'
    value: assistantEndpoint
  }
  {
    name: 'Assistant__Allowed'
    value: assistantAllowed
  }
], setting => !empty(setting.value)), empty(assistantKey) ? [] : [
  {
    name: 'Assistant__Key'
    secretRef: 'assistant-key'
  }
])

var feedbackSecrets = empty(feedbackPassword) ? [] : [
  {
    name: 'feedback-password'
    value: feedbackPassword
  }
]

var feedbackEnv = concat(filter([
  {
    name: 'Feedback__To'
    value: feedbackTo
  }
  {
    name: 'Feedback__Host'
    value: feedbackHost
  }
], setting => !empty(setting.value)), empty(feedbackPassword) ? [] : [
  {
    name: 'Feedback__Password'
    secretRef: 'feedback-password'
  }
])

resource api 'Microsoft.App/containerApps@2024-03-01' = {
  name: 'ca-motifflab-api${suffix}'
  location: location
  tags: appTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    managedEnvironmentId: environment.id
    configuration: {
      activeRevisionsMode: 'Single'
      secrets: concat(assistantSecrets, feedbackSecrets)
      ingress: {
        external: true
        targetPort: 8080
        transport: 'auto'
        allowInsecure: false
      }
    }
    template: {
      containers: [
        {
          name: 'api'
          image: image
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
          env: concat([
            {
              name: 'Auth__Authority'
              value: authAuthority
            }
            {
              name: 'Auth__Audience'
              value: authAudience
            }
            {
              name: 'Cosmos__Endpoint'
              value: cosmosEndpoint
            }
            {
              // DefaultAzureCredential signs in as this user-assigned identity.
              name: 'AZURE_CLIENT_ID'
              value: identity.properties.clientId
            }
            {
              // The sender's address from the ingress, which the limits of 0055 count by.
              name: 'ASPNETCORE_FORWARDEDHEADERS_ENABLED'
              value: 'true'
            }
            {
              name: 'Cors__Origins'
              value: 'https://${webHost}'
            }
            {
              name: 'Cors__OriginPattern'
              value: 'https://${siteHost[0]}-([0-9]+|develop)\\.[a-z0-9]+\\.${siteHost[1]}\\.azurestaticapps\\.net'
            }
          ], assistantEnv, feedbackEnv)
          probes: [
            {
              type: 'Startup'
              httpGet: {
                path: '/health'
                port: 8080
              }
              periodSeconds: 2
              failureThreshold: 30
            }
          ]
        }
      ]
      scale: {
        minReplicas: 0
        maxReplicas: 2
      }
    }
  }
}

output url string = 'https://${api.properties.configuration.ingress.fqdn}'
