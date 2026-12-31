# 0050 · The API on App Service, always on

Status: accepted by Andrei for the test environment, 2026-12-31. Changes 0014 (where the hosted API runs) for `develop`;
`main` stays in Container Apps until the first outside users.

## Context

Both servers sleep when idle, and the first request pays for it: the API answered after 24 s, the scan server after 48 s
(measured in December 2026), and the iPad showed «Не отвечает» or the Pro plan late. Andrei asked for a copy of the real
production on cheaper resources, without a cold start, on a managed service with a clear bill, within the Visual Studio
credit of $150 a month that his other project shares. The first form of this record moved both servers; told that a long
PDF would then take up to four times longer, he chose the same day to move only the account, the plan and the pieces,
which must be there at sign-in, and to leave scanning, which works in the background, where it reads pages in parallel.

## Decision

### 1. The API on App Service

One Linux plan, B1 (1 core, 1.75 GB), Poland Central, $13 a month without VAT: the published code on Azure's .NET 10
image, Always On, a flat price and a health check. No image of ours, so Microsoft patches the system and .NET under it.

### 2. The scan server stays in Container Apps, woken ahead

It keeps up to four copies of 4 cores, so up to four pages are read at once (0035), and sleeps when idle. So that a scan
seldom waits for it, the iPad asks its `/health` as soon as the musician opens the choice of a file to read, while they
still look for it; the question carries nothing of theirs. A wake that is not used costs about $0.04. No timer keeps the
server awake: always awake it costs from $95 a month.

### 3. Money starts only by Andrei's hand

A plan is billed from the moment it exists, so no workflow makes one: `infra/azure/app-service.ps1` does, run by Andrei,
with a budget that e-mails him at 80 % and 100 % of $150. The workflow deploys onto the plan once it exists.

### 4. The old API stays for now

Develop's API in Container Apps is no longer deployed to and sleeps at no cost. Builds that name its address keep working,
and the way back is one repository variable. It is deleted once no installed build names it. The address is Azure's own
until the app has its new name. The iPad takes it from `Account.json`; «Очистить всё» also recognises Test's API by its
host name (`TestLibrary.deletesOnline`), so a new address, a domain included, changes both.

## Rejected

- **The scan server on App Service** (B3, $53): it never sleeps, but one page at a time makes a long PDF up to four times
  longer, and four such copies pass the limit.
- **The scan server always awake in Container Apps**: from $95 a month, up to $315 at work.
- **A Premium plan now** (from $65): slots and zones matter for users, not for tests. Production takes it.

## Consequences

- About $13 a month more, and up to about $5 of waking and reading. At $150 everything in the subscription stops.
- Basic has no slots: a deploy or Azure's maintenance can pause the API for a short time. The credit subscription has no
  guarantee of service and is for tests, not for users.
- Production will be the same files with `branch=main` and a Premium plan, in a paid subscription. Azure cannot rename a
  resource, so production's names are chosen after the app's new name.
