# 0049 · The notes of a recording heard on the iPad

Status: accepted for Andrei's own builds, 2026-12-30: the plan of builds 1.30 to 1.36 agreed by Andrei on 2026-12-29
(build 1.34, #1453). Whether the network's weights may ship in TestFlight, the App Store or Pro is open: Andrei decides
before the first such build (section 4).

## Context

The recording's screens of build 1.35 help a musician pick a piece up by ear: hints on a stretch of the recording and «один звук», both free and with
no network (0025: what runs on the device is free). Both need the notes of that stretch. The scan server hears whole
recordings (0014), for Pro and online. The trial of 2026-12-30 compared what can run on an iPad: Basic Pitch is small but
not good enough; Transkun V2, one of the server's engines, found 2,145 of 2,224 starts and gave 25 that are not there.

## Decision

### 1. One port, an engine behind it

`RecordingNotes` is what a screen asks: the notes of a stretch, what was heard so far, how fast this iPad hears. It hears
the recording in the background, what the musician looks at first, and keeps what it heard in Caches. The engine is a
`RecordingNotesSource`; another, such as the scan server, takes its place in `RecordingNotesSources.current()` with no change to
the screens.

### 2. Transkun V2 as Core ML

The network's two parts are converted (`tools/transkun`); its spectrum, the choice of the best notes and the reading of
their edges are Swift (`Import/RecordingNotes/Transkun`), held to the Python package's own numbers by tests. It runs on the
processor and the Neural Engine, never the graphics processor, which draws the notes. It hears 16 seconds at a time and
loses a third of the notes in less, so the recording is cut into steps of 13 seconds, each heard with 2 seconds before it
and 1 after (`HearingWindows`). These notes are not music-core's events: they never enter the piece.

### 3. Approximate, and never slower than the work

What it hears is a rough range and never the truth (Andrei, 2026-12-29); a screen that shows it says so. An iPad whose
fastest window takes more than 5 seconds hears no further, and the port says that it is too slow. It waits while the iPad is hot.

### 4. The weights

The weights are MIT, but were trained on MAESTRO, whose licence (CC BY-NC-SA 4.0) forbids commercial use. That is
enough for Andrei's own builds and not for a release: `tools/transkun/README.md` says what is to decide and how to take the
model out.

## Consequences

- The app grows by 32 MB, and so does the repository.
- A second place hears recordings beside the server. They do not meet: the server's notes become the piece's Notes, these
  only help on the recording's screen.
