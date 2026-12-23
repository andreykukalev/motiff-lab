# Acceptance tests

How every acceptance test of Motiff Lab is written (Andrei, 2026-12-23): it says what to do and what must come out, so
that he can go through it on the iPad line by line. It applies to every build and every milestone's issues. The form is
that of an ordinary manual test case, with the fields a small team needs
([Qase](https://www.qase.io/blog/how-to-write-test-cases/),
[TechTarget](https://www.techtarget.com/searchsoftwarequality/tip/Software-testing-sample-test-cases-with-templates)).

## Template

```markdown
### <number>. <what the musician does, in a few words>

**We check:** <one sentence: what this test is for>

**Needed first:** <only what the test cannot start without; leave the line out otherwise>

<in Andrei's document only: a picture of the screen at the step that shows the main thing, with a caption>

| No. | What to do | What must happen |
| --- | --- | --- |
| 1 | <one action: what to tap and where it is on the screen> | <what is seen or heard right after it> |
| 2 | … | … |
```

The document for Andrei adds, once, before the tests: a table of the tests with a status each (not checked, passed, not
passed, could not check) and room for the number of the step that failed; how to prepare the iPad; what is new; a
picture of the screen with every button named and explained; the actions most tests share (choosing bars, clearing them,
setting a phrase's edge). What agents decided without him stands after the tests, never inside one.

## The document is a manual too

Andrei also learns from it what the screen has (2026-12-23): he sees a button and must be able to find out what it is.

1. **What is new** in the build stands at the start, each item with the test that checks it.
2. **Every test has a picture** of the screen at the step that shows the main thing. The issue needs none.
3. **Every button on the screens the tests open is explained**, also one that no test touches: what it is, what it
   does, which test checks it. The numbers on the picture lead to the rows of a table; the panels stand after the tests.
4. **A button that is accepted in a later milestone** is said to be so. One that does nothing is reported to the lead,
   who takes it out of the build until its screen exists (a decision of the agents, not Andrei's words).
5. **The pictures match the build.** A mockup made from the canvas «Полка» and the kit and captioned as a mockup is
   enough; it is checked against the code once the part is merged. A screenshot of the build is used where one exists;
   new ones are taken only when Andrei asks (`governance/README.md`, "Design before code").

## Rules

1. **One test, one task of a musician**, usually 5–8 steps. A longer one is two tests, in the same issue.
2. **A step is one action** and starts with it: tap, choose, drag, listen. No step describes a situation. A tap that
   only prepares the action (stop the music, close a panel) may stand before it in the same step.
3. **It says what to tap:** the button's name as the screen shows it, and where it stands. A button without a caption
   has the name the document's picture gives it.
4. **Every step has a result** that is seen or heard. "Works correctly" is none; "the bars are highlighted" is one.
5. **Two people go through it the same way.** A step that can be read in two ways is rewritten.
6. **The piece and the bars are examples.** Name one where it helps, as "for example", in the step or under "Needed
   first". An exact bar is required only where the test makes no sense on another, and the test says why.
7. **Everyday words.** No words from the code, no internal names, no term the screen does not show. A word of the
   screen that is not clear by itself is explained beside it.
8. **What must not happen** stands in the result of the step where it would be noticed.
9. **One step that does not match fails the test.**
10. **Questions and decisions** stay outside the tests.
11. **Before he sees it**, check each button's name and place in the app's code, and walk through the test in your
    head from its first step, including what the step before leaves switched on. For a screen that is not built yet
    the source is the canvas «Полка» and the kit; check again once the part is merged.

## Example

Not like this: "Place: none chosen, the cursor stands inside the second own phrase. I start: the sound is standing. I
do: touch repeat, then the button the app offered."

But like this:

**Needed first:** a piece with two phrases you have marked. Nothing is highlighted.

| No. | What to do | What must happen |
| --- | --- | --- |
| 1 | Tap a note inside the second phrase once | The red line stands at that note. Nothing is highlighted, the repeat button is pale |
| 2 | Tap the repeat button (two arrows in a loop) | At the bottom: a line saying that no place is chosen and a button that offers phrase 2. No music starts |
| 3 | Tap that button | The second phrase is highlighted, the repeat button is lit. No music starts |

## Whose is what

- **The meaning is Andrei's:** what is checked and which result is right. Until he settles a test, agents write and
  reword its steps and keep his meaning. After that every change, however small, is a question to him
  (`roles/product-lead.md`, "A milestone", step 2).
- **Two copies.** Andrei reads and corrects the Russian document, with the Russian names of the buttons; the milestone's
  description links it. The issue holds the same test in English, step for step, with the names of
  `src/ipad/App/MotiffLab/Workspace/Words/Workspace.en.json`. The lead carries his correction into the issue the same
  day. Where the two differ, the Russian document is right.
- The tester's detailed checks (`roles/tester.md`) come from these tests and do not replace them.
