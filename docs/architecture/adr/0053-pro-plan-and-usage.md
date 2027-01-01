# 0053 · The Pro plan and what is used of it

Status: accepted (Andrei, 2027-01-01: start the code of Pro at once). Built in parts: 1 the month's counters and the
strong answers, 2 recordings and scans, 3 the plan's record and Apple's notices. Replaces the sentence of 0018, section
12, that payment will grant the Pro role.

## Context

Pro is sold through the App Store: a trial of 14 days, a month or a year, 16 days of grace when a payment fails, gifts by
Apple's codes. It holds 100 pages of scans and photos, 60 minutes of recordings and 30 strong answers a month, the same
in the trial and in a gift. Until now a server knew Pro only as an app role in the token, and nothing was counted but the
assistant's turns a day, in memory.

## Decision

### 1. The API counts, the month runs from the subscription's day

`ProUsage` (music-core, `Accounts`) is the rule: the limits, the month (from the day the subscription began, for a yearly one
too; from the 31st it renews on the last day of a shorter month), what is left, and that a thing counted under a name counts
once. Nothing left over passes to the next month. An account with Pro by its role has no such day: its months run from the
first thing counted.

The API keeps one document a player (`player.usage`, in the container of the projects, so Azure needs nothing new) and adds
to it through `UsageBook`, which reads again and retries when two requests meet. It holds dates, counts and the names of what
was counted (hashes and job ids), never music or words. `GET /account` shows it; the app computes no limit itself.

`DELETE /me` leaves this document, or deleting the pieces would give the month anew. It is to go with the
account itself, once the API can delete the sign-in (`infra/README.md`), and the privacy notice must say so before the release. «Очистить всё» of a testing cycle clears it.

### 2. What counts, and when

- **A strong answer:** a whole answer of the app's strong model. Steps with tools, a failed or broken answer and a question on
  the musician's own key do not count. After the 30th the simple model (`Assistant:SimpleModel`) answers, and its reply says
  when the strong one is back (`strongAgain`). Where no simple model is set, the strong one goes on and is only counted.
- **A page, a minute** (part 2): when the server has read it and the musician takes the result, so an error or a cancel before
  that costs nothing. The scan server asks and tells the API with the musician's own token, just checked; no secret is shared
  and no token is kept. A recording's part is named by the hash of its sound and a job of pages by its id, both signed with
  a key the scan server keeps to itself, so a part sent again is free and a player cannot name one first at a smaller amount. The seconds that parts overlap are left out.

When the counter cannot be read or kept within 5 seconds, the musician is served all the same, and the log says so.

### 3. Whose plan it is (part 3)

The API keeps the plan's record: trial, bought, in grace, cancelled, given or ended, until when, and Apple's original
transaction. Apple's signed notices and its status answer write it, never the app's word. A subscription belongs to one
Motiff Lab account and is never moved by the app. Nothing of the musician's is deleted when it ends. The `Pro` role stays for
testers and for gifts before the store; no server writes roles.

## Rejected

- **The role as the plan.** Writing it needs a directory-wide admin right for the API, and it reaches the app only with a new token.
- **A container or database of its own.** The player's partition already holds all that is theirs, and a new one waits for a hand in Azure.
- **Counting on the device.** It would differ between iPads and could be changed.
- **Reserving before reading and giving back after.** A crash in between would keep what was never read.

## Consequences

- Several parts under way at once may together go a little over a limit; the overrun is one recording or one job.
- The assistant's turns a day stay as a guard against a runaway client, apart from the month.
