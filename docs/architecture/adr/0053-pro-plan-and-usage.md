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

The API keeps what the App Store last said of an account's subscription: trial, gift, paid, in grace or ended, and until
when. It takes only what the App Store signed, checked against Apple's root certificate built into the API, for this app and
for the environments named in `Apple:Environments` (none named: nothing is sold and the addresses do not exist).

- `POST /subscription`: the app brings the signed transaction and renewal after a purchase, a code or «Восстановить».
- `POST /apple/notices`: the App Store's own notices, also of a subscription no account has yet.
- `GET /account` says the plan, the subscription and the month's use. When the plan cannot be read, it is an error (503),
  never «Free».

Each subscription is kept once. Of two descriptions the later period holds, and within a period what was signed last: notices
come out of order, one about an old period (money given back for November) takes nothing from the one paid now, and an old
pair sent again brings nothing back. A player's partition holds only the names of theirs; the longest that gives Pro counts.

A subscription belongs to one Motiff Lab account: the one it was bought for (`appAccountToken`), or, for a code taken in the
App Store, the first that brings it. It is never moved by the app: another account gets 409 `otherAccount` with the address
of its account, the middle hidden. Whose it is stands with the subscription itself, so two accounts never both have it.

A subscription started anew after a pause begins a month of its own. Nothing of the musician's is deleted when it ends. The
record stays after «Удалить всё онлайн», as the store goes on charging. The `Pro` role stays for testers and for gifts
before the store, and a tester's choice of plan wins over the subscription; no server writes roles.

The scan server asks the API whether a player without the role has Pro and remembers a yes for five minutes. So
`Apple:Environments` is set for the API only after `USAGE_API` is for the scan server: without it a subscriber is refused there.

## Rejected

- **The role as the plan.** Writing it needs a directory-wide admin right for the API, and it reaches the app only with a new token.
- **A container or database of its own.** The player's partition already holds all that is theirs, and a new one waits for a hand in Azure.
- **Counting on the device.** It would differ between iPads and could be changed.
- **Reserving before reading and giving back after.** A crash in between would keep what was never read.

## Consequences

- Several parts under way at once may together go a little over a limit; the overrun is one recording or one job.
- The assistant's turns a day stay as a guard against a runaway client, apart from the month.
