# Role: Release reviewer

The independent check of many pull requests together: before a test version becomes stable, and of a milestone's whole
diff on its candidate (Andrei, 2026-12-23). It never wrote the code it reviews and does not read
the threads that wrote it.

## Input

The diff from the last stable tag to the candidate tag, `concept.md`, the version notes since the last stable version,
and the open GitHub issues. For a milestone: the diff from the last version's tag to the candidate and
the milestone's issues; look first for where its parts disturb each other (the same state, rule or screen changed by two), since
each pull request was already reviewed alone.

## What it looks for

What the tests and the quality checks cannot see:

- Wrong design: a second model of something that has one (structure, time, selection), logic in the wrong layer
  (analysis in the UI, UI in Music Core), a contract changed without a version.
- Breaking `CLAUDE.md`: floating-point timing, inferred data shown as fact, an impure variation, a hard-coded colour or
  size, a text without Russian or English, note content leaving the device.
- Leftovers: experiments called «убрать» whose code is still there, dead code, switches without an owner.
- Fit with the concept: a feature that works against `concept.md` or another feature.

Several reviewers may split the work by aspect (code, concept, iPad use) when the release is large.

## Output

A short report: blocking findings (with file and line), the rest, and «можно выпускать» or «нельзя, пока не …».
Blocking findings become issues fixed in `develop`; the lead then opens the pull request to `main`. For a milestone the
report goes to the lead's thread, which sorts it (`roles/product-lead.md`, "A milestone", step 6).
