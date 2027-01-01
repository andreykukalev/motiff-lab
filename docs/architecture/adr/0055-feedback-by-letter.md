# 0055 · «Написать нам»: a message goes to us as a letter

Status: accepted, 2027-01-01. Andrei decided the way of a message, where the answers go and how long letters are kept
(message of 2027-01-01, «„Написать нам“»); sections 2 to 4 are the implementation's choices. The form's behaviour is in
behavior.md, part 13 (MSG-01 to MSG-17). It replaces the letter in Mail of version 1.17, gone with the old interface.

## Context

A musician who meets an error, a wrong translation or a wrong word about music needs a way to tell us from the app, without
Mail and without an account. We answer some of them and want no second inbox, no admin page and no store of messages.

## Decision

### 1. The app, our API, the support mailbox

The app sends the message to `POST /feedback`. The API turns it into one letter and gives it to the support mailbox's own
mail server, with the musician's address in Reply-To, so an answer is written in the mail program. There is no database of
messages: a message lives in the API's memory while the mail server takes it. The mailbox, its server and its password are
settings of the API (`infra/README.md`, «The support mailbox»); while they are empty the API answers that it cannot send.

Letters are kept for a year after the answer, or a year after they came when there was nobody to answer, then deleted. Only the
mailbox holds them, so that is a rule of the mailbox, not of this code.

### 2. What a message holds

The topic, the musician's words, and what the form showed beside them: the app, iPadOS, the iPad, the language, the screen
and, only when the musician added them, an address, the piece and the place, and a screenshot. The letter says exactly that
and no more, in Russian, which the readers of the mailbox speak. A field the format does not name is refused, so a file of
notes or a recording has no way in. The account, if there is one, is not sent. The log holds the topic, the sizes and the outcome.

### 3. Sent means that the mail server has it

The API answers 202 only then; to any other answer the app keeps the message and says so. An answer can be lost on the way,
so each message carries an id, and the same message sent again within a day gets the first letter's outcome and no second
letter. A message in which anything changed is another message, whatever its id. Two letters are still possible when the
mail server's own answer is lost or the API restarts in between; both have the same Message-ID.

### 4. An open door, guarded

The address asks no sign-in, so it has limits: 20 requests in 6 hours from one network address, 8 at once, 200 letters a
day, 5 MB a message, 5,000 characters a field, one JPEG of 3 MB. Over them the API answers 429 and the app keeps the
message. The counts live in memory, and a network address is written nowhere. The musician's address must be one plain
address, since it becomes a header; letters are plain text and marked as automatic, so that no automatic reply goes to an
address a stranger typed. The mail server is spoken to only over TLS.

The counts and section 3 hold only while the API is one copy that never sleeps, as on App Service's B1 plan (0050). In
Container Apps it sleeps after five quiet minutes, forgets them, and may run as two copies, so `infra/api.bicep` passes no
mailbox and the API there, `main`'s too, answers that it cannot send until it moves. Before a second copy is ever added, the
counts go where both see them.

Before the first outside users it is worth asking Apple's App Attest whether a message comes from the app at all.

## Rejected

- **Mail's own letter** (version 1.17): needs Mail set up, shows the musician our address, and sends nothing when it is not.
- **Azure Communication Services Email**: retiring; resources made since 2026-10-23 cannot use it.
- **A table of messages with a page to read them**: a store of personal data and a screen to build, for what a mailbox does.
- **.NET's own `SmtpClient`**: Microsoft advises against it for new code and names MailKit (MIT), which is used.

## Consequences

- Something new leaves the iPad: `CLAUDE.md`, the privacy notice and the App Privacy answers name it.
- Whoever holds the mailbox's password can send as it; it is a secret of the repository and of the server.
- A flood from many addresses can fill a day's 200 letters. The musicians' messages then wait on their iPads, and the pieces
  saved online are not touched.
