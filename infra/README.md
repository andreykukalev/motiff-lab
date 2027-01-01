# Infrastructure

**Status (2026-11-16):** the web app is archived ([0032](../docs/architecture/adr/0032-ipad-first-web-archived.md)). Its Static Web App `swa-motifflab` (Free plan, with the environment `develop`) is kept but no longer updated: CI publishes, provisions `main.bicep` and deploys only while the repository variable `WEB_ACTIVE` is `true`, and it is not set. Everything else here (sign-in, the API, the databases, the scan servers, the develop environment, the CI identities) is shared with the iPad app and in service. `develop.ps1` and `test-site-signin.ps1` belong to the archived web. Web-only and shared components: 0032, "Infrastructure".

The web app needs one Azure resource: a Static Web App on the Free plan in East US 2 ([`main.bicep`](main.bicep)), `swa-motifflab` in `rg-motifflab`, next to the scan server, the API and their database. The app runs fully in the browser (see [docs/architecture/adr/0001-stack.md](../docs/architecture/adr/0001-stack.md)). The hosted scan server and the database are below.

Static Web Apps is only offered in a few regions. West Europe, the only EU one, stopped accepting new Static Web Apps in 2026-11 (`RequestDisallowedByAzure`), so the app is in East US 2. Static content is served from the global edge; the region holds the app's metadata and, later, its managed Functions.

## Files

| File | What it is |
| --- | --- |
| [`main.bicep`](main.bicep), [`main.bicepparam`](main.bicepparam) | The app's infrastructure. CI provisions it on every push to `main`. |
| [`bootstrap.bicep`](bootstrap.bicep) | One-time CI identity: a user-assigned managed identity with GitHub OIDC federated credentials (`main` and pull requests) and Contributor on the resource group only. |
| [`bootstrap.sh`](bootstrap.sh) | The first setup, from when the web app lived alone in another subscription. Replaced by `azure/setup.ps1`. |
| [`scan.bicep`](scan.bicep) | The hosted scan server (decision records [0014](../docs/architecture/adr/0014-hosted-scan-server.md), [0035](../docs/architecture/adr/0035-scan-jobs-four-engines.md)): the app, 4 vCPU and 8 GiB, scaled on HTTP requests and on its job queue, in `rg-motifflab`. Deployed by the `Scan server` workflow, not by CI. |
| [`scan-base.bicep`](scan-base.bicep) | What the scan server stands on, made once by Andrei: its own Container Apps environment `cae-motifflab-scan` (workload profiles, the Consumption profile only), its identity `id-motifflab-scan`, the job storage (account `stmlscan<13 characters>`, queue `scan-units`, container `scan-jobs`, a rule deleting job blobs after a day) and the identity's roles on that queue and container. See [Scan jobs](#scan-jobs). |
| [`azure/ipad.ps1`](azure/ipad.ps1) | Lets the iPad app sign in, once: its MSAL redirect `msauth.com.andreykukalev.motifflab://auth` on the web app's registration *Motiff Lab*, with public client flows and native authentication (the app's own sign-in forms) on. `setup.ps1` does the same for a new tenant. |
| [`azure/test-site-signin.ps1`](azure/test-site-signin.ps1) | Lets players sign in on the web test site (develop), once: its address as a single-page-app redirect on the web app's registration *Motiff Lab*. CI writes the same sign-in settings there as on the main address. |
| [`azure/password-signin.ps1`](azure/password-signin.ps1) | Moves the sign-in tenant set up before version 1.8 from a code sent by email to email and password, once: the flow *Motiff Lab sign-in* to *Email with password* and the Email OTP method on for «Forgot password?». `setup.ps1` does the same for a new tenant. See [Sign-in by email and password](#sign-in-by-email-and-password). |
| [`azure/scan-probe.ps1`](azure/scan-probe.ps1) | Makes the scan servers' probe key, once, or a new one with `-Rotate`: the repository secret `SCAN_PROBE_KEY`, which the live check sends and the `Scan server` workflow passes to `scan.bicep`. See [The probe key](#the-probe-key). |
| [`azure/pro.ps1`](azure/pro.ps1) | Gives a player Pro or makes them a tester: the API's app roles `Pro` and `Tester` in the sign-in tenant (0018 section 12). See [Pro and testers](#pro-and-testers). |
| [`azure/setup.ps1`](azure/setup.ps1), [`azure/MotiffAzure.psm1`](azure/MotiffAzure.psm1) | One-time, in the subscription with `rg-shared`: the group `rg-motifflab` with its CI identity, the web app's Static Web App, Motiff Lab's database, the API's identity with access to that database only, the players' sign-in tenant, the repository variables, then the first deploys. |
| [`api.bicep`](api.bicep) | The Motiff Lab API (`src/backend/MotiffLab.Api`) in its Consumption-only environment `cae-motifflab`, signing in to Cosmos DB as `id-motifflab-api`. Deployed by the `API` workflow once sign-in and the database are set up. |
| [`dev-env.bicep`](dev-env.bicep) | The develop environment's own servers and data, in `rg-motifflab-dev`: the API's Container Apps environment `cae-motifflab-dev`, the scan server's base (`scan-base.bicep` with `branch=develop`), a serverless Cosmos DB account with the same database and container, the API's identity `id-motifflab-api-dev` (that database only) and the CI identity `id-motifflab-github-dev` (Contributor on this group only, signing in from `develop`). See [The develop environment](#the-develop-environment). |
| [`azure/dev-env.ps1`](azure/dev-env.ps1) | Sets up the develop environment, once: creates `rg-motifflab-dev`, deploys `dev-env.bicep` there and sets the repository variables `AZURE_DEV_CLIENT_ID`, `AZURE_DEV_RESOURCE_GROUP`, `COSMOS_ENDPOINT_DEV`, `API_URL_DEV` and `SCAN_URL_DEV`. Changes nothing in `rg-motifflab`. Running it again is safe. |
| [`app-service.bicep`](app-service.bicep) | The App Service plans of the always-on servers and the storage of that scan server's jobs ([0050](../docs/architecture/adr/0050-servers-on-app-service.md)). Billed from the moment it is deployed, so only Andrei deploys it. |
| [`api-app.bicep`](api-app.bicep), [`scan-app.bicep`](scan-app.bicep) | The API and the scan server on those plans. Deployed by the `API` and `Scan server` workflows from `develop`. |
| [`scan-jobs.bicep`](scan-jobs.bicep) | The storage of a scan server's jobs with the server's roles on it: a module of `scan-base.bicep` and `app-service.bicep`. |
| [`budget.bicep`](budget.bicep) | E-mails at 80 % and 100 % of $150 a month for the whole subscription. |
| [`azure/app-service.ps1`](azure/app-service.ps1) | Moves the develop servers to App Service, once, and starts the bill: see [Always on](#always-on). |
| [`azure/reset-dev-data.ps1`](azure/reset-dev-data.ps1) | The spare for all players' data: empties the develop environment's whole database (deletes and recreates the container `projects` in `cosmos-motifflab-dev-*` with the same settings). Refuses any other account or group. The normal way is the apps' «Очистить всё»: see [A fresh testing cycle](#a-fresh-testing-cycle). |

## How deploys work

The `CI` workflow ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) builds and tests, publishes the web app, then signs in to Azure through OIDC as the bootstrap identity. No Azure secret is stored in GitHub: the Static Web Apps deployment token is read at run time.

- **Push to `main`**: deploys `main.bicep` (incremental), then deploys the app to production.
- **Push to `develop`**: deploys the app to the Static Web App's environment `develop`, the web test site, with develop's own API and scan server ([below](#the-develop-environment)).
- **Pull request**: builds and tests only. There are no preview sites (Andrei, 2026-10-31): a preview can't sign in, and the iPad app opens the production site, so a change is checked there after it is merged.
- Until the bootstrap has set the `AZURE_*` repository variables, the deploy steps are skipped.
- **While the web is archived** (0032): none of the above deploys. Publishing, `main.bicep` and the Static Web Apps deploy run only when the repository variable `WEB_ACTIVE` is `true`; Andrei sets it when he reactivates the web (`docs/web-archive.md`). The `API` and `Scan server` workflows deploy as before.

## One-time setup

`azure/setup.ps1` sets up everything, the web app included: see [Setting up the services and sign-in, once](#setting-up-the-services-and-sign-in-once). Until 2026-10-30 the web app lived alone in the *Visual Studio Professional* subscription, set up by `bootstrap.sh`; Azure cannot move a resource to a subscription of another tenant, so `setup.ps1` creates a new Static Web App in `rg-motifflab`, with a new address, and points CI's `AZURE_*` variables at it. The old site stops getting deploys and can then be deleted.

## The scan server, the API and the database

These live with the web app in the subscription that holds `rg-shared`, in the resource group `rg-motifflab` (Poland Central), so the API reaches its database with its own identity and no keys. Everything signs in to Azure as the one CI identity: the services through the `AZURE_SERVICES_*` repository variables, CI's web app deploys through `AZURE_*`, both set to that group by the setup script.

The scan server (`src/backend/omr`) is published and deployed by [`.github/workflows/scan-server.yml`](../.github/workflows/scan-server.yml) whenever `src/backend/omr` or `scan.bicep` changes on `main`, or when run by hand from the Actions tab; from `main` it waits for Andrei's approval (the Environment `production`). The same workflow deploys develop's copy from `develop` ([below](#the-develop-environment)). It builds the image (about 2 GB, longer than CI's 5 minutes, hence its own workflow), pushes it to `ghcr.io/andreykukalev/motiff-omr`, and deploys `scan.bicep`; the job summary shows the server's address. The API's [`.github/workflows/api.yml`](../.github/workflows/api.yml) does the same for `src/backend/MotiffLab.Api` and `api.bicep`. Until the setup below has run, both only publish their images.

Nothing here has a standing cost: the environments have no load balancer, no dedicated workload profile and no Log Analytics workspace, the apps scale to zero, the job storage holds a day of scans at most (cents a month), the database stays within the free tier, and External ID is free for the first 50,000 monthly active users.

### Scan jobs

From version 1.3 the scan server reads scans as jobs, each page by four engines side by side ([0035](../docs/architecture/adr/0035-scan-jobs-four-engines.md)), so it needs 4 vCPU and 8 GiB a copy and somewhere to keep the jobs:

- **4 vCPU and 8 GiB** are what the Consumption profile of a *workload profiles* environment gives an app, with images up to 8 GB a replica (the server's is about 6.7 GB); a Consumption-only environment such as `cae-motifflab` stops at 2 vCPU and 4 GiB, and an environment cannot change its type. So the scan server moves to its own environment, `cae-motifflab-scan`; the API stays in `cae-motifflab`. Without a dedicated profile there is no plan management charge: the environment costs nothing by itself.
- **The jobs** lie in a storage account of their own: the units' messages in the queue `scan-units`, the pages, units and readings in the container `scan-jobs`. The server signs in as `id-motifflab-scan`, which may read and write that queue and that container only (Storage Queue Data Contributor, Storage Blob Data Contributor); the account takes no keys at all. The server deletes a job 10 minutes after its result was fetched and a day after it was made at the latest; a lifecycle rule deletes any job blob not written for a day, as a backstop (Azure runs it about once a day).
- **Scale:** besides the HTTP rule, a rule on the queue's length (as `id-motifflab-scan` too) wakes a copy while any unit waits, is read or waits for a retry, one more copy for each 4 units, up to `maxReplicas`; once every job is finished the app scales to zero.
- **Why the base is its own file:** the `Scan server` workflow signs in as a Contributor, which may not give roles; Andrei's own sign-in makes the base once, and `scan.bicep` only finds it.

**Once, in this order** (by Andrei; the players' cloud server changes only with the release to `main`). The `Scan server` workflow change that waits for the base is merged first, or with the server's change. Until the base exists in a group, the workflow deploys nothing there and says so.

develop (`rg-motifflab-dev`):

1. `.\infra\azure\dev-env.ps1`: deploys the base as part of `dev-env.bicep` and sets `SCAN_URL_DEV` to the new address.
2. `az containerapp delete --resource-group rg-motifflab-dev --name ca-motifflab-scan-dev --yes`: the old app lives in `cae-motifflab-dev`, and an app cannot move to another environment. It keeps nothing: `/recognise` deletes each upload when it answers.
3. `gh workflow run scan-server.yml --ref develop` (or *Run workflow* on `develop`): the run's summary shows the address.
4. `Environments.Test.Scan` in `src/ipad/App/MotiffLab/Account.json` becomes that address.

The release (`rg-motifflab`):

1. Before the release pull request: `az deployment group create --resource-group rg-motifflab --name scan-base --template-file infra/scan-base.bicep` (new setups: `setup.ps1` does it).
2. Right before approving the `Scan server` deploy from `main`: `az containerapp delete --resource-group rg-motifflab --name ca-motifflab-scan --yes`; then approve.
3. `gh variable set SCAN_URL --body <the address>`, and `Account.Scan` in `Account.json` becomes it. The address is known once the base is deployed (step 1: `https://ca-motifflab-scan.<defaultDomain of cae-motifflab-scan>`, the deployment's `scanUrl` output), so the `Account.json` change can go into the release pull request itself. iPad builds with the old address cannot scan until they are updated.

## The develop environment

A version is tried on the web test site and on the iPad before it reaches `main`, so it has its own servers and data in their own group, `rg-motifflab-dev`, in the same subscription and region (Andrei chose a separate group, 2026-11-11; [0014](../docs/architecture/adr/0014-hosted-scan-server.md), item 15):

| `rg-motifflab-dev` | `rg-motifflab` (main) |
| --- | --- |
| Container Apps environment `cae-motifflab-dev` | `cae-motifflab` |
| API `ca-motifflab-api-dev`, as `id-motifflab-api-dev` | `ca-motifflab-api`, as `id-motifflab-api` |
| Scan server `ca-motifflab-scan-dev` in `cae-motifflab-scan-dev`, as `id-motifflab-scan-dev`, its jobs in `stmlscan<13 characters>` | `ca-motifflab-scan` in `cae-motifflab-scan`, as `id-motifflab-scan` |
| Serverless Cosmos DB `cosmos-motifflab-dev-<8 characters>`, database `motifflab`, container `projects` | the players' real database |
| CI identity `id-motifflab-github-dev`: signs in from `develop`, Contributor on this group only | `id-motifflab-github` |

Shared by both: the sign-in tenant (the same accounts and the roles Pro and Tester), the Static Web App (its environment `develop` is the web test site) and the images on `ghcr.io` (one package each, tagged by commit; the newest also `latest` from `main`, `develop` from `develop`).

- **Set up once** by Andrei: `.\infra\azure\dev-env.ps1` (as `setup.ps1`, in PowerShell with the Azure and GitHub CLIs). It creates the group, deploys [`dev-env.bicep`](dev-env.bicep) and sets `AZURE_DEV_CLIENT_ID`, `AZURE_DEV_RESOURCE_GROUP`, `COSMOS_ENDPOINT_DEV`, `API_URL_DEV` and `SCAN_URL_DEV` (`https://ca-motifflab-api-dev.<environment's domain>`, and `https://ca-motifflab-scan-dev.<domain of cae-motifflab-scan-dev>`).
- **Deploys**: a push to `develop` that changes the API (or music-core) or the scan server runs the `API` or `Scan server` workflow, which deploys the same `api.bicep` or `scan.bicep` with `branch=develop` (the names above) into `rg-motifflab-dev`, at once and without approval, signed in as `id-motifflab-github-dev`; *Run workflow* on `develop` does the same by hand. Until `AZURE_DEV_CLIENT_ID` is set, those runs only say so and deploy nothing. `main` deploys exactly as before, after Andrei's approval.
- **The web test site** gets `API_URL_DEV` and `SCAN_URL_DEV` in its `appsettings.json` (CI, on every deploy from `develop`), or main's addresses while they are not set. The develop servers allow the test site's origin (`<name>-develop.<region>.<n>.azurestaticapps.net`, the same rule as main's).
- **The iPad** knows both environments: `src/ipad/App/MotiffLab/Account.json` has main's servers (`Account`) and develop's (`Environments.Test`, the same addresses as `API_URL_DEV` and `SCAN_URL_DEV`: change them there if those change). A version build (`src/ipad/build-version.sh v0.<n>`, a tag not in `main` yet) starts in Test, a version in `main` in Main, and Settings → Account → «Окружение: Основное | Тестовое» switches, shown only in a version build or to a tester. Each environment has its own library on the iPad (Main's in Documents, as before, so the pieces already there stay Main's; Test's in `Documents/Test`, with its own sync records), Test is marked «Тест», and in a version build Main is read only until «Разрешить запись в Основное» is turned on for that build ([src/ipad/README.md](../src/ipad/README.md#main-and-test-environments)).
- **The data**: pieces saved on the test site or a version build live in the test database, never next to the players' real data. They reach the main database only through the released version or an export. Nothing cleans the test database without asking Andrei; for a new testing cycle a player empties their own test data and every device's test library with «Очистить всё», or Andrei empties all of it with the spare script ([below](#a-fresh-testing-cycle)).
- **Cost**: none standing until the servers are [always on](#always-on). Both Container Apps scale to zero; the serverless account bills only requests and storage (cents a month at test use); Container Apps' free grant is per subscription.
- **Remove it all** at once: `az group delete --name rg-motifflab-dev`, then delete the six `*_DEV*` repository variables, and the test site falls back to main's servers; remove `Environments` from the iPad's `Account.json` and its builds know only Main.

### Always on

The develop servers move to App Service, where they never sleep ([0050](../docs/architecture/adr/0050-servers-on-app-service.md)): `app-motifflab-api-dev` on the plan `asp-motifflab-api-dev` (B1, about $13 a month) and `app-motifflab-scan-dev` on `asp-motifflab-scan-dev` (B3, about $53). They keep the identities and the database of the table above; the scan server's jobs have a storage account of their own, `stmlscanas<13 characters>`.

1. `.\infra\azure\app-service.ps1`, once, by Andrei: the budget, the plans, the storage, the variables `AZURE_DEV_APP_SERVICE` (`true`), `API_URL_DEV` and `SCAN_URL_DEV`, then both workflows on `develop`. If the subscription has no App Service quota in Poland Central, it says where to ask for it. **The bill starts here.**
2. From then on a push to `develop` deploys to App Service only. The Container Apps stay as they were last deployed, for the builds that name their addresses, and cost nothing asleep.
3. `Environments.Test` in `src/ipad/App/MotiffLab/Account.json` becomes the new addresses, after the live check has read a page and a large recording there. In the same change `TestLibrary.deletesOnline` accepts the new API host instead of `ca-motifflab-api-dev`, with its tests (`EnvironmentTests`, `TestLibraryTests`): otherwise «Очистить всё» stops deleting online.

**To go back:** `gh variable set AZURE_DEV_APP_SERVICE --body false`, run both workflows on `develop`, and put the old addresses back in `Account.json`. **To stop the bill**, delete both apps, `az webapp delete --resource-group rg-motifflab-dev --name <app>`: a plan goes with its last app. A plan that is still there is billed even when empty: `az appservice plan delete --resource-group rg-motifflab-dev --name <plan>`. `dev-env.ps1` sets `API_URL_DEV` and `SCAN_URL_DEV` to the Container Apps again: run `app-service.ps1` after it.

### A fresh testing cycle

The test environment exists only for testing; the main one holds the real scores. To start a testing cycle from an empty library everywhere (Andrei, 2026-11-13), press one button on one device:

- **«Очистить всё»** ("Clear everything"): Settings → «О приложении» ("About"), on the iPad while it works in Test, or on the web test site (shown only on the test site's address). After a confirmation, signed in, it:
  1. empties the player's data in the test database: the API's `POST /me/reset` deletes their pieces and profile there and records a reset stamp in their partition (`src/backend/MotiffLab.Api/TestReset.cs`; a small document `player.reset` that no list shows as a piece). The endpoint exists only on develop's API, the one whose database is `cosmos-motifflab-dev-<8 characters>`; on main's it is 404;
  2. clears the test library on this device, and keeps the stamp as applied here;
  3. reaches the player's other devices by itself: develop's API sends the stamp with every list of projects (the header `Motiff-Reset`), and a device that sees a newer stamp than the one it applied clears its own test library before its sync sends or fetches anything. The iPad does it when the library opens, comes back to the screen, after a piece closes or on sign-in (in Test, signed in with the same account); the web test site when its library opens or the page comes back into view (signed in, saving online on), and then it loads again. A save from a device that has not applied the reset yet is refused (409, the code `reset`, from the header `Motiff-Reset-Seen`), so nothing from before the reset comes back. A device that is signed out, or in Main, hears nothing and keeps its library.

  What a device clears is what the button clears there. On the iPad: Test's project files (`Documents/Test/*.motiff.json`), its sync records (`sync-test.json`) and its folder-import records (`LibraryImport/test`: the folders added, the import job, the recognition batch, the playlists kept on the iPad and their copies); Main's library stays as it is. On the web: the site's own storage of the library in that browser (its IndexedDB stores and the library's entries in local storage); the interface language, the theme, the settings, the sign-in and the scan server address stay. Only the app's own files: the player's PDFs, recordings and folders added by link are never touched.

- **The spare, for all players at once**: `infra/azure/reset-dev-data.ps1` empties the whole test database, every tester's data, from Windows PowerShell in the clone (`C:\_DATA\Sources\GH\motiff-lab`), with the Azure CLI signed in as for `dev-env.ps1`:

  ```powershell
  .\infra\azure\reset-dev-data.ps1 -WhatIf   # shows what would go, changes nothing
  .\infra\azure\reset-dev-data.ps1           # asks "Empty the test database? [y/N]"; -Yes skips the question
  ```

  It finds the account by `dev-env.bicep`'s rules (the one `cosmos-motifflab-dev-<8 characters>` in `rg-motifflab-dev`, tagged `env=develop`) and stops before changing anything if what it finds is not that: another group, main's `cosmos-motifflab-<subscription>`, none or two. It shows about how many items the container `projects` of the database `motifflab` holds (every player's pieces and profiles; Azure Monitor's count, a few minutes behind), then deletes the container and creates it again, empty, with the settings it read from it just before: partition key `/ownerId` (the same key version), the same indexing policy, serverless. The API's data access is granted on the database, so it keeps working; nothing else changes. It tells no device: the reset stamps go with the container, so afterwards each player presses «Очистить всё» once on one device, and their other devices follow.

## Setting up the services and sign-in, once

On your own computer, in a clone of this repository, with the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) 2.60 or later and the [GitHub CLI](https://cli.github.com) (on Windows: `winget install Microsoft.AzureCLI GitHub.cli`), in PowerShell (Windows PowerShell 5.1 or PowerShell 7):

```powershell
git pull
.\infra\azure\setup.ps1
```

If Windows refuses to run scripts, start it with `powershell -ExecutionPolicy Bypass -File .\infra\azure\setup.ps1`. The script signs in where it needs to (a browser window opens: choose the account that owns *[Andrey Kukalev] Visual Studio Premium*, not a work account), shows what it will create, and asks once. Then:

1. it adds up the RU/s the shared account's databases already use. If Motiff Lab's 400 RU/s fit in the free 1000, it creates the database `motifflab` with the container `projects` (partition `/ownerId`) there, changing nothing on the account itself or its other databases. If they don't (cix's two databases take 800), it creates Motiff Lab's own serverless account `cosmos-motifflab-<subscription prefix>` in `rg-motifflab` instead, with the same database and container: no reserved RU/s, billed only for requests and storage (cents a month at this use; Andrei's choice, 2026-10-30). A later run finds that account and keeps it;
2. creates `rg-motifflab` with the CI identity `id-motifflab-github` ([`bootstrap.bicep`](bootstrap.bicep), Contributor on that group only), `id-motifflab-api`, with data access to the `motifflab` database only, and the web app's Static Web App `swa-motifflab` ([`main.bicep`](main.bicep), Free plan), whose address it keeps as `WEB_HOST`;
3. creates the sign-in tenant (Microsoft Entra External ID, `motifflab.onmicrosoft.com`, Europe, 5 to 30 minutes), linked to `rg-motifflab`, signs in to it (a second browser window), and registers *Motiff Lab API* (scopes `Projects.ReadWrite` and `Scan`, v2 tokens) and *Motiff Lab* (the web app, with the redirect URIs of the Static Web App and of `dotnet run`), consents for every player, and creates the flow *Motiff Lab sign-in* (sign up and sign in with an email and a password, a forgotten password reset with a code sent by email: [below](#sign-in-by-email-and-password)). If the Azure CLI may not create flows in the tenant, it says how to make that one in the Entra admin center, and waits;
4. sets the repository variables (identifiers, not secrets): `AZURE_*` and `AZURE_SERVICES_*`, `WEB_HOST`, `COSMOS_ENDPOINT`, `AUTH_AUTHORITY`, `AUTH_AUDIENCE`, `AUTH_CLIENT_ID`, then `SCAN_URL` and `API_URL`;
5. runs the `Scan server`, `API` and `CI` workflows and waits for each. GitHub makes a new package private, Container Apps pulls without credentials, and GitHub has no command to change a package's visibility: the first time, the script opens the package's settings page (*Change visibility*, *Public*), waits, and re-runs the workflow.

CI then builds the web app with the sign-in settings from those variables (it writes `wwwroot/appsettings.json` before publishing; the committed file stays empty, so pull request builds and local builds have no accounts unless you fill it in). Running the script again is safe: it finds what is there and adds only what is missing. `-SkipDeploy` stops before the workflows; `-Domain <name>` picks another sign-in domain if `motifflab` is taken.

Google, Microsoft and Apple are added by hand ([below](#sign-in-through-google-microsoft-and-apple)). The iPad app signs in with the web app's registration on its own iOS redirect, so it has the same scopes, consent and roles: run `.\infra\azure\ipad.ps1` once for a tenant set up before it.

### Sign-in by email and password

Since version 1.8 (с-5, Andrei, 2026-12-01) players sign in with their email and a password, not a code sent by email each time. A sign-in by email code gives refresh tokens that live 24 hours, so the iPad asked to sign in again every day («Войдите снова»); a password gives 90 days, and each renewal brings a new one ([refresh tokens](https://learn.microsoft.com/entra/identity-platform/refresh-tokens#token-lifetime)). The tenant, its registrations, the authority and the scopes stay as they are, so the iPad's `Account.json` does not change: the flow is chosen by the app it includes, not by name in the authority.

- **For the tenant set up before**: `.\infra\azure\password-signin.ps1` (no subscription needed). It sets the flow's local accounts to *Email with password* ([Graph: add](https://learn.microsoft.com/graph/api/onauthenticationmethodloadstartexternalusersselfservicesignup-post-identityproviders) and [remove](https://learn.microsoft.com/graph/api/onauthenticationmethodloadstartexternalusersselfservicesignup-delete-identityproviders) a flow's identity providers) and turns the Email OTP method on, which sends the code of «Forgot password?» ([self-service password reset](https://learn.microsoft.com/entra/external-id/customers/how-to-enable-password-reset-customers)). Where the Azure CLI may not, it prints the admin center's clicks. One tenant serves Main and Test, so it runs once.
- **Players who signed up with a code keep getting a code**: External ID changes the method for new players only ([update sign-in methods](https://learn.microsoft.com/entra/external-id/customers/concept-authentication-methods-customers#update-sign-in-methods)), and such an account has no password for «Forgot password?» to reset (["passwordless email-OTP accounts don't have a password to reset"](https://learn.microsoft.com/entra/identity-platform/reference-native-authentication-password-reset)). An administrator's *Reset password* on the user gives a temporary password the player changes at their next sign-in ([manage customer accounts](https://learn.microsoft.com/entra/external-id/customers/how-to-manage-customer-accounts#reset-a-users-password)); that this moves a code account to a password is not documented, so it is tried on a test account first. Deleting the account and signing up again is not the way: the new account is a new `oid`, so its projects online, Pro and Tester stay with the old one.
- **Undo**: the flow's *Identity providers*, *Email one-time passcode*, in the Entra admin center. It too changes new players only: those who signed up with a password keep it.

### Sign-in through Google, Microsoft and Apple

Andrei asked for it on 2026-12-25; none was ever set up in this tenant before. Each provider needs an application of its own there and is then set in the [Entra admin center](https://entra.microsoft.com), tenant Motiff Lab, *External Identities*, *All identity providers*, and ticked in the flow *Motiff Lab sign-in*, *Identity providers*. The app has no button for them yet: native authentication has no such flow, so they will open their page. Return addresses, with `<id>` = `205b6585-e9bb-4f4b-becc-4845fe31cbaf`:

- `https://motifflab.ciamlogin.com/<id>/federation/oauth2`
- `https://motifflab.ciamlogin.com/motifflab.onmicrosoft.com/federation/oauth2`

- **[Google](https://learn.microsoft.com/entra/external-id/customers/how-to-google-federation-customers)** (free): in Google Cloud a project, the consent screen (*External*, published, authorized domains `ciamlogin.com` and `microsoftonline.com`), an OAuth client *Web application* with the two addresses above and the five more on Microsoft's page. Its client ID and secret go to *Built-in*, *Google*.
- **[Microsoft account](https://learn.microsoft.com/entra/external-id/customers/how-to-microsoft-accounts-federation-customers)** (free): an app registration for *any organizational directory and personal Microsoft accounts*, platform *Web*, the two addresses, a client secret (it expires, at most after 24 months). Then *Custom*, *Open ID Connect*: endpoint `https://login.microsoftonline.com/consumers/v2.0/.well-known/openid-configuration`, issuer `https://login.live.com`, `client_secret`, scope `openid profile email`, response type `code`. It does not work for a Microsoft account that is a guest of the tenant, which the account that made the tenant may be.
- **[Apple](https://learn.microsoft.com/entra/external-id/customers/how-to-apple-federation-customers)** (needs the paid Apple Developer Program): an App ID with *Sign in with Apple*, a Services ID with the return addresses, a key (`.p8`). Apple's secret is renewed by hand every 6 months.

**One person, several ways.** External ID does not join an account made with a password and one made through a provider, even with the same email ([Microsoft's answer](https://learn.microsoft.com/answers/a/12355392)): Google with the email of a password account is refused and the page asks for the password. With another email it is a new account: no Pro, no Tester, none of the pieces saved online. An administrator, or our API with the right to change users, can join them by adding the provider's identity to the user's [`identities`](https://learn.microsoft.com/graph/api/resources/objectidentity) in Microsoft Graph; the app has no such function.

### What the account pages wait for

«Настройки → Учётная запись и тариф» on the iPad (2.0, canvas B-97, B-156 to B-161) needs two changes here that only Andrei makes:

- **The app's own forms** (AC-04, AC-05, AC-15: sign-in, new account, new password) need native authentication, off by default: `.\infra\azure\ipad.ps1` turns it on, once more for a tenant set up before 2.0 ([Graph: `nativeAuthenticationApisEnabled`](https://learn.microsoft.com/graph/api/resources/application), [by hand](https://learn.microsoft.com/entra/identity-platform/how-to-native-authentication-configure-app)). Until then every form says that signing in by email is not turned on (AADSTS55113); who is signed in stays so. The flow's password and the code of «Forgot password?» are set by `password-signin.ps1`. A new account's email is confirmed with a code. The forms take only an email and a password; Google, Microsoft and Apple will open their page ([above](#sign-in-through-google-microsoft-and-apple)).
- **Deleting the sign-in itself** (B-161, the email). The API's `DELETE /me` erases everything the player keeps in the database (pieces, playlists, name and photo) but the count of what Pro used this month (0053), which is to go together with the user; their user in the sign-in tenant stays, and the app says so. A player cannot delete their own user: Microsoft Graph's [`DELETE /users/{id}`](https://learn.microsoft.com/graph/api/user-delete) needs the application permission `User.ReadWrite.All` with an administrator's consent. So the API needs a registration of its own in the sign-in tenant with that permission and a credential kept as a Container App secret, a right over every player's account that Andrei decides on. The App Store asks for it (5.1.1(v)) before the release.

## Pro and testers

What runs on the device is free; scanning and transcription on Motiff Lab's server, saving online and the assistant are Pro ([0018](../docs/architecture/adr/0018-redesign.md), section 12). A player's plan is an app role of *Motiff Lab API* in the sign-in tenant, so it travels in their access token and the API and the scan server check it on every request without a database (`MotiffLab.MusicCore.Accounts.Plans`, `src/backend/omr/app/auth.py`): `Pro` allows those features; `Tester` may also switch between Pro and no Pro in Settings to test both, sent as the `Motiff-Plan` header, which the servers trust only from a tester. Reading, listing and erasing projects saved online need no Pro, so a player who leaves Pro keeps their data. Testers, and people given Pro before the App Store sells it, get the role with (a subscription will be a record in the API, [0053](../docs/architecture/adr/0053-pro-plan-and-usage.md)):

```powershell
.\infra\azure\pro.ps1 -Email you@example.com -Pro -Tester   # adds the two roles the first time, then assigns them
.\infra\azure\pro.ps1 -List
```

The player must have signed in once. The role reaches them at their next sign-in (or within an hour). `-Remove` takes a role away.

## The assistant's model

The assistant's relay (`POST /assistant/turn`, [0028](../docs/architecture/adr/0028-ai-bar-edits.md) section 4, `src/backend/MotiffLab.Api/Assistant`) is deployed with the API but calls no model until one is configured. Until then it answers "not configured", and the app sends no notes. To switch it on:

1. Choose the provider (decision 4 in `governance/README.md`). The API has two adapters (`src/backend/MotiffLab.Api/Assistant`): Claude through the official Anthropic SDK, for two providers, and a GPT model through the official OpenAI SDK on Azure OpenAI's Responses API. The provider is chosen by settings alone:
   - `anthropic`, the Claude API, billed by Anthropic. In the [Claude Console](https://platform.claude.com), create a workspace for Motiff Lab ([Create workspace](https://platform.claude.com/settings/workspaces/new)), give it a monthly limit of about $20 ([Spend limits](https://platform.claude.com/settings/spend-limits), *Workspace limits*; the Default Workspace takes no limit), add credits ([Billing](https://platform.claude.com/settings/billing)) and create an API key in that workspace ([API keys](https://platform.claude.com/settings/keys)).
   - `foundry`, Claude on Microsoft Foundry, billed through the Azure subscription (it needs a pay-as-you-go payment method; credit-only, free-trial and student subscriptions are refused). In [Microsoft Foundry](https://ai.azure.com/), open or create a project, then *Model catalog*, choose the Claude model, *Deploy*, *Custom settings* (steps: [Deploy and use Claude models in Microsoft Foundry](https://learn.microsoft.com/azure/foundry/foundry-models/how-to/use-foundry-models-claude)). Note the resource's name (in its endpoint `https://<resource>.services.ai.azure.com/anthropic`), the deployment's name, and the API key (the resource's *Home* page or the deployment's *Details* tab). A spending cap is an Azure budget on the subscription ([Cost Management budgets](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/budgets)); a budget alerts, it does not stop the calls.
   - `azure-openai`, a GPT model on Azure OpenAI in Microsoft Foundry, billed through the Azure subscription (credit subscriptions included). In [Microsoft Foundry](https://ai.azure.com/), open or create a project, then *Model catalog*, choose the model (recommended: `gpt-6.1-sol`), *Deploy*, deployment type *Global Standard* (steps: [Deploy Microsoft Foundry Models in the Foundry portal](https://learn.microsoft.com/azure/foundry/foundry-models/how-to/deploy-foundry-models)). Note the resource's name (in its endpoint `https://<resource>.openai.azure.com`), the deployment's name, and the API key (the resource's *Home* page or the deployment's *Details* tab). The API calls the resource's v1 Responses API (`https://<resource>.openai.azure.com/openai/v1/responses`), statelessly (`store: false`): nothing of a turn is kept by the service. The spending cap is an Azure budget, as for `foundry`.
2. Add the provider's API key as the repository secret `ASSISTANT_API_KEY` ([New repository secret](https://github.com/andreykukalev/motiff-lab/settings/secrets/actions/new)): the Console API key for `anthropic`, the Foundry key for `foundry`, the Azure OpenAI resource's key for `azure-openai`. It reaches the Container App only as the secret `assistant-key`, read as `Assistant:Key`.
3. Add these repository variables ([New repository variable](https://github.com/andreykukalev/motiff-lab/settings/variables/actions/new)). They are identifiers, not secrets:
   - `ASSISTANT_PROVIDER`: `anthropic`, `foundry` or `azure-openai` (`Assistant:Provider`); empty or anything else leaves the assistant "not configured";
   - `ASSISTANT_MODEL` (`Assistant:Model`): for `anthropic` the model id, empty for the default `claude-opus-5-5`; for `foundry` the deployment's name, empty when it was left as `claude-opus-5-5`; for `azure-openai` the deployment's name, required (such as `gpt-6.1-sol`; without it, not configured);
   - `ASSISTANT_ENDPOINT` (`Assistant:Endpoint`): for `foundry` the resource's name or its endpoint `https://<resource>.services.ai.azure.com/anthropic` (without it, not configured); for `azure-openai` the resource's name or its endpoint `https://<resource>.openai.azure.com` (without it, not configured); for `anthropic` leave it empty;
   - `ASSISTANT_ALLOWED`: the object ids of the accounts allowed, comma-separated. Find yours in the [Entra admin center](https://entra.microsoft.com/#view/Microsoft_AAD_UsersAndTenants/UserManagementMenuBlade/~/AllUsers): switch to the `motifflab` tenant, open *Users*, then your account, and copy *Object ID*.
4. Merge the pull request *API deploy: pass the assistant's model settings*. It changes `.github/workflows/api.yml`, so Andrei merges it. With it, the workflow passes the secret and the variables to `api.bicep` (parameters `assistantKey`, `assistantProvider`, `assistantModel`, `assistantEndpoint` and `assistantAllowed`), and the merge deploys the API with them. After a later change of the key or a variable, re-run the [API workflow](https://github.com/andreykukalev/motiff-lab/actions/workflows/api.yml).

Limits are settings of the API: `Assistant:DailyRequests` (200 turns a day for each account by default), `Assistant:TimeoutSeconds` (the time a model has for one turn, 120 by default; the iPad waits 150 seconds, so more than about 140 needs a longer wait there), `Assistant:SimpleModel` (the model or deployment, at the same provider and key, that answers once an account has used its 30 strong answers of the month, 0053; empty by default: then the strong one goes on and is only counted; it gets the same `Assistant:Effort`, so it must be a model that takes one), `Assistant:MaxTokens` (the longest reply in tokens, the model's thinking included, 16000 by default: a safety ceiling, not a length answers aim at) and `Assistant:Effort`, how hard the model thinks (`low`, `medium`, `high`, `xhigh` or `max`; `medium` by default; on `azure-openai` it is the reasoning effort, `max` sent as `xhigh`). On Claude each request caches the instructions and the tools; on `anthropic`, a request the model declines is retried on Anthropic's fallback model (`fallbacks: "default"`), and on `foundry` and `azure-openai` the app says that there is no answer and why, as it does for an answer cut off by the token limit, refused by the content filter or late. A turn is at most 256 KB, and a question takes at most 8 tool calls. The API logs the outcome, counts, tokens and timing of each turn, never its content. To switch the model off, delete the secret, or empty `ASSISTANT_PROVIDER`, and re-run the workflow.

## The support mailbox

«Написать нам» (`POST /feedback`, [0055](../docs/architecture/adr/0055-feedback-by-letter.md), `src/backend/MotiffLab.Api/Feedback`) is deployed with the API but sends nothing until a mailbox is set; until then it answers "not configured", and the app keeps the message. It works only on [App Service](#always-on): in Container Apps the API sleeps and forgets its limits, so `api.bicep` takes no mailbox. To switch it on, or to change the mailbox later (no new app is needed):

1. Have a mailbox only for this, with two-step sign-in and a password for apps (at Google: [App passwords](https://myaccount.google.com/apppasswords)). Its provider must take mail on port 587 with STARTTLS. Microsoft's personal mailboxes no longer take a password there.
2. Add that password as the repository secret `FEEDBACK_PASSWORD` ([New repository secret](https://github.com/andreykukalev/motiff-lab/settings/secrets/actions/new)). It reaches the API only as `Feedback:Password`.
3. Add two repository variables ([New repository variable](https://github.com/andreykukalev/motiff-lab/settings/variables/actions/new)): `FEEDBACK_TO`, the mailbox's address (`Feedback:To`), and `FEEDBACK_HOST`, its mail server, such as `smtp.gmail.com` (`Feedback:Host`).
4. Re-run the [API workflow](https://github.com/andreykukalev/motiff-lab/actions/workflows/api.yml). Each letter comes from the mailbox to itself, so its copies in *Sent* fall under the year's rule of 0055 too.

## The probe key

The live check of the scan servers (version 1.8) sends a one-page public-domain PDF (`src/backend/omr/tests/fixtures/probe/`) through the same job path as the iPad (`POST /jobs`, its status, its result, `DELETE`), with a probe key in the `Motiff-Probe` header in place of a player's sign-in (`src/backend/omr/app/probe.py`). A probe is nobody's: it reaches no player's jobs and no plan, sends at most 2 pages a job, and makes at most 10 jobs a day on each server, counted in the job storage, so a leaked key is no free scan service (exact within a copy of the server; copies counting at the same moment may each let one through, so at worst 10 a copy running, 40 with the 4 copies). Each probe job is a line in the server's log, refused probes at most one line a minute with how many more; never the key.

1. `.\infra\azure\scan-probe.ps1` makes the key (32 random bytes) and sets it as the repository secret `SCAN_PROBE_KEY` through `gh`'s standard input, one key for both servers. Running it again changes nothing; `-Rotate` makes a new key, and `-Show` prints a key it makes. GitHub never gives a secret back, and the key never appears on a command line or in a file.
2. The `Scan server` workflow passes the secret to `scan.bicep` (parameter `probeKey`), which puts it in the Container App as the secret `probe-key`, read as `PROBE_KEY`. Without the parameter, or with a key shorter than 32 characters, the server has no probe and answers `401` with `"code": "probe"`.
3. A server takes a new key on its next deploy: re-run the `Scan server` workflow on `develop`, and on `main` with Andrei's approval.

### The live check

[`.github/workflows/scan-check.yml`](../.github/workflows/scan-check.yml) runs [`src/backend/omr/live_check.py`](../src/backend/omr/live_check.py) on the Test and Main scan servers of `src/ipad/App/MotiffLab/Account.json`, each in a job of its own: it wakes the server (`/health`, up to 4 minutes), makes a job of the probe's page with `SCAN_PROBE_KEY` (sent again only when nothing of it reached the server: no connection, 502 or 503, as the iPad does; each job is one of the day's 10), waits for it (15 minutes at most; a job answered 404 is lost at once), reads the result, deletes the job, and passes when at least one engine read at least `minNotes` notes whose upper staff begins with `firstPitches` (`src/backend/omr/tests/fixtures/probe/expected.json`). A red job names the server and why: *address unreachable*, *probe refused* (no key on the server or in GitHub, or 10 probes that day), *no notes* or *wrong notes*, with what each engine read.

- **Daily** at 05:17 UTC, from `main`'s copy of the workflow and of `Account.json`. GitHub e-mails a failed scheduled run to whoever last changed its schedule, so Andrei, who merges it, if his notification settings send Actions e-mails (*Settings → Notifications → Actions*); nothing else is notified.
- **With each tag:** the `Version` workflow runs it beside the tag: from `develop` on Test (a test version starts in Test, and Main's server takes new code and the key only with a release), from `main` on both. A failure makes that run red and e-mails Andrei but does not stop the tag, since an iPad version may have nothing to do with scanning.
- **By hand:** *Run workflow* on the Actions tab checks both.
- Each run is one probe job a server, of the 10 a day the server takes.

## Changes later

- Change infrastructure by editing `main.bicep`; the PR shows the `what-if`, and merging applies it.
- The CI identity is Contributor on the resource group, which includes the identity itself. That is acceptable for a single-owner project; move it to its own resource group if more people get write access to the repository.
- To rotate the deployment token: `az staticwebapp secrets reset-api-key --name swa-motifflab --resource-group rg-motifflab`. Nothing else needs to change.
- To add a custom domain, use `Microsoft.Web/staticSites/customDomains` in `main.bicep` after the DNS record exists.
