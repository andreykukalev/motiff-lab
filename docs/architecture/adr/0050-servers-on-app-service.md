# 0050 · The servers on App Service, always on

Status: accepted by Andrei for the test environment, 2026-12-31. Changes 0014 and 0035 (where the hosted servers run)
for `develop`; `main` stays in Container Apps until the first outside users.

## Context

Both servers sleep when idle, and the first request pays for it: the API answered after 24 s, the scan server after 48 s
(measured in December 2026), and the iPad showed «Не отвечает» or the Pro plan late. Andrei asked for a copy of the real
production on cheaper resources, without a cold start, on a managed service with a clear bill and no containers or
machines to look after, within the Visual Studio credit of $150 a month that his other project shares.

## Decision

### 1. App Service on Linux, one plan a server

| | Plan | How it runs | A month, Poland Central, without VAT |
| --- | --- | --- | --- |
| API | B1: 1 core, 1.75 GB | published code on Azure's .NET 10 image | $13 |
| Scan server | B3: 4 cores, 7 GB | the image of 0035 | $53 |

Both have Always On, a flat price and a health check. The API needs no image of ours, so Microsoft patches the system and
.NET under it. The scan server's engines (Java, PyTorch, models) need their own image. They do not share a plan: a page
takes every core for minutes, and the API must answer meanwhile.

### 2. One page at a time

One copy of the scan server reads one page by its four engines side by side; Container Apps read up to four pages at once
on four copies. A long PDF therefore takes up to four times longer. In return no page waits for a server to wake.
Measured with the server's image held to 4 cores and 6 GiB: the probe's page took 93 s and at most 3.3 GiB. The plan's
own cores are not measured yet: the live check does that first, and a unit's limit is 5 minutes.

### 3. Money starts only by Andrei's hand

A plan is billed from the moment it exists, so no workflow makes one: `infra/azure/app-service.ps1` does, run by Andrei,
with a budget that e-mails him at 80 % and 100 % of $150. The workflows deploy onto the plans once they exist.

### 4. The old servers stay for now

The Container Apps of `develop` are no longer deployed to and sleep at no cost. Builds that name their addresses keep
working, and the way back is one repository variable. Each scan server has its own job storage, so neither reads the
other's jobs. They are deleted once no installed build names them. The addresses are Azure's own until the app has its
new name. The iPad takes them from `Account.json`; «Очистить всё» also recognises Test's API by its host name
(`TestLibrary.deletesOnline`), so a new address, a domain included, changes both.

## Rejected

- **The scan server always awake in Container Apps**: $95 a month asleep and up to $315 at work; with the rest it passes $150.
- **One plan for both**: $13 less, and the API slows down while a page is read.
- **Premium plans now** (from $65 each): slots and zones matter for users, not for tests. Production takes them.

## Consequences

- About $66 a month more, about $117 with what the subscription spends already. At $150 everything in it stops.
- Basic has no slots: a deploy or Azure's maintenance can pause a server for a short time. The credit subscription has no
  guarantee of service and is for tests, not for users.
- Production will be the same files with `branch=main` and a Premium plan, in a paid subscription. Azure cannot rename a
  resource, so production's names are chosen after the app's new name.
