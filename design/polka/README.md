# Kit «Полка»

The design kit of version 2.0 of the iPad app (`docs/architecture/adr/0041-polka-interface.md`), as Andrei handed it
over on 2026-12-15. Version of the kit: 2026-12-15, updated the same day after his answers to the implementation's
questions (pressed and on states, the dark page's pens and markers, the sizes the canvas alone gave, the portrait panel);
updated on 2026-12-17 (rules revision 36, tokens version 1797542426-092a) with the corrections of that day and his answers
to them: the library card, the one red cursor (`color.playhead`), the light whole-piece strip 48 high, the sight-reading
exit slider, their text styles, sizes, opacity and threshold. Rules revision 39 (2026-12-18) adds the recording's
segment and cursor and the one speed control of the notes and the recording (− and + by 5 %, the number opens the
presets and the slider), with the icons `loopin` and `loopout`. The tokens of 2026-12-18 (Andrei's answers on the speed
control) add only: `typography.speed-value` and `preset`, `size.speed-popover` and `size.slider`, and in `behavior` the
hold's times (`repeat-delay`, `repeat-interval`, `repeat-fast-after`, `repeat-interval-fast`) and `speed-step`. Rules revision 52
(2026-12-21) adds «Лист на пюпитре»: the light shelf (`color.shelf`, `size.shelf` 88, `size.play` 76, `size.reach` 64), the
place's fill at 0.12 (`color.band`), the strip at rest and open (`size.strip-rest` 32, `size.strip` 96), the cue (`size.cue`,
`shadow.cue`, `typography.label-cue`), the library card's and the speed popover's styles and `color.dark.surface-selected`. Rules revisions 53 and 54
(2026-12-22) add the answers to the implementation («Ответы агенту реализации») and «Работа музыканта как опора»
(rule 19), and the icon `mtag`; the tokens did not change. Rules revision 103 and the tokens of 2026-12-22, 13:42Z
(the kit's page 1797946914-2e46; revisions 55–101 included) add the assistant at full strength (rule 20), the fact's
basis tag and the «не хватает» line (rule 19), own finger digits and the page number, with `typography.page-number`,
`hand-place-long`, `basis-tag`, `lacking`, `hand-digit`, `answer-lead`, `answer-head`, `source-tag`, `size.basis-tag`,
`color.question-bubble` and `color.source-reading` with their dark values (`color.dark.question-bubble`,
`color.dark.source-reading`). `typography.answer-head` names `font.family.serif`, which the kit does not hold; the
generator reads it as the titles' family, which B-24 draws it in, until the kit names one (`tools/polka/build.mjs`). The same
page adds `behavior.ru.md`, the interface behaviour moved out of the brief; the icons did not change. Rules revision 108
(2026-12-22, Andrei's answers of 21:54Z on rule 19; revisions 104–107 included) changes four rules and the canvas's
count (226 screens): a place's takes by containment with «Внутри фразы 2» («Записи себя»), «Повтор» with no place and
its notice «Место не выбрано» with «Выбрать фразу N» alone («Стрелки на полке»), «Ваше место» by an own phrase's or
part's name in the musician's hand («Библиотека: карточка пьесы»), and the labels' empty section (T-06); the tokens,
`behavior.ru.md` and the icons did not change (the tokens page is still 1797946914-2e46).
Rules revision 114 (2026-12-22, 22:26Z; revisions 109–113 included) adds Andrei's answers on the assistant
(«Ответы разработчику об ассистенте»: one list of the consent and what is «новое» in it, places named in the question,
«Приложение этого не определило», the source under a short answer, all conversations kept, the account's pages and «ИИ»
early; 235 screens); no token, icon or behaviour changed.
Rules revision 136 (2026-12-23, 09:03Z; revisions 115–135 included, with the falling notes of 123) adds «Семь правок после
ревью глазами музыканта»: the shelf's six constant targets with Play in the middle, the hand always on it, its two rows
in portrait and in half the screen, the place's panel, «Ещё» in groups, the count-in, a phrase's edge inside a bar and
the opening; what of it is built is in the code maps. Tokens: `size.shelf-portrait` 152 (was 124). `behavior.ru.md` is the
source's text of the same day; the icons did not change.
Rules revision 143 (2026-12-23, evening; the tokens' page is 1798050362-f297) adds «Полка „Место в центре“, PDF и скрытие
панелей» (PS-01…PS-16), which wins over every older word about a big Play in the middle, six targets, the metronome by
the arrows or the place's block on the left. Tokens: `size.play` 64 (was the circle of 76), new `size.shelf-place`,
`shelf-place-long`, `shelf-step`, `shelf-hand`, `shelf-tempo-step`, `shelf-tempo`, `paper-margin`, `hit-place-edge`,
`hit-cursor`, `hit-staff`, `hit-notehead`, `motion.panels` and `behavior.tap-slop`. `behavior.ru.md` adds 4.2.16, and
phrases in a PDF in 4.3.11, and changes 4.3.12, 4.3.14, 4.11.10 and, at its end, the numbered answers about «Метка»
and the place in the shelf's middle; the icons did not change. The shelf is built to it since build 1.26 (the drafts' shelf comes with
their screen); hiding the panels and the PDF are not yet part of this list: the code maps say what is built.
Rules revision 168 (2026-12-24; revisions 144–167 included; the tokens' page is 1798117359-bcc5) adds one rule for hiding
the panels on every screen of a piece, every state of a PDF, the white page and the check of 24 December. The page of notes, of
a PDF and of a draft is white in the dark theme too (`color.page`), and what lies on it takes the light values, so
`color.dark.pen` and `color.dark.marker` are gone; what surrounds the page stays dark. `color.page-warm` («Тёплая бумага»)
is a proposal Andrei has not approved and is not built (#1279). The icons did not change. What the app does not have of it
yet: `product/v20/m01/kit-2412-differences.md` in the project files.
Rules revision 176 (2026-12-24, afternoon; revisions 169–175 included; the tokens' page is 1798123435-0bc4) adds «Стилус без
панелей» (ST-01…ST-21; `behavior.ru.md`, 4.11.9): the stylus writes at once and has no modes, «Назад» on the margin, the
palette at the tip, and × for «Готово» in the pen's capsule. It is not built: milestone 03. New is the icon `fill`
(«Закраска» with its own sign, no longer the marker's); no token changed.
Rules revision 212 (2026-12-25; revisions 177–211 included; the tokens' page is 1798167014-99f9) adds the note screen of
25 December (NE-01…NE-34): «Боковая панель и страница», «Другие iPad», «Возврат и метроном на полке», the phrases with
gaps, the comparison and the whole piece. Tokens: `size.panel-portrait` is gone; new `size.panel-width-narrow` 320 and
`size.notes-width-min`, which is 90 mm of the screen's glass, the kit's only value that is not in points
(`PolkaMillimetres`), and for what is still to come the back button, the metronome's beats, the message's line, the quick
choice, the compared places' frame, the whole piece's gaps, `behavior.message-duration`, `label-hold` and
`whole-piece-scale`. Built of it: the panel at the side however the iPad is held, or a window (#1350); the rest comes with
builds 1.28 to 1.31 (`product/v20/note-screen-25-12/plan.md` in the project files). The icons did not change.
Rules revision 261 (2026-12-26; revisions 213–260 included; the tokens' page is 1798303543-d44c) adds what followed the
check of build 1.28.1, the recording's screens for picking up by ear and «Свой чат»: part 5 of `behavior.ru.md` wins over
its older parts. Tokens: `behavior.touch-slop` 24 with `touch-return` takes the place of `tap-slop` 10; new `touch-catch`,
`touch-hold`, `line-catch`, `window-close`, `tempo-fine-step`, the count-in's bars, the recording's `onset-…`, `segment-step`
and `tuning-hint`, and the sizes `line-toggle`, `window-bar`, `zoom-row`, `ear-row`, `ear-shelf`, `again-button` and
`chat-note`. Icons: 16 new (`library`, `fall`, `phrases`, `keyboard`, `vert`, `horiz`, `again`, `hold`, `sound` and others), and
`loopout` looks the other way. Nothing of it is built with these copies; it comes with builds 1.30 to 1.33. Until then a tap
still slips by 10 points, `drag-start` in `tools/polka/kit-measures.json`, where a hold and a drag begin (Andrei, 2026-12-26).
Rules revision 270 (2026-12-26, evening; revisions 262–269 included; the tokens' page is 1798313584-b907) adds Andrei's
answers before build 1.30: the row «‹ Инструменты» of a tool, the shelf in one row from 1172, the open line of «Стр.», what
a touch and a drag do in the falling notes. Tokens: `size.shelf-tempo-step` 48 (was 54), `shelf-tempo` 72 (was 78) and
`back-button` 70 (was 108); new `size.shelf-one-row`, `fall-bar-min`, `tools-back-row` and `behavior.fall-drag`;
`back-button-narrow` and `lead-sign-narrow` are gone. The icons did not change.
Rules revision 316 (2026-12-29; revisions 271–315 included; the tokens' page is 1798551935-2c42) comes with Andrei's
assignment of 29 December, builds 1.30 to 1.36; part 9 of `behavior.ru.md` wins over its older parts. Tokens: the windows'
tones `color.window`, `track`, `side`, `raised` with `shadow.field` and `pill`, `color.trial`, `trial-tint`, `key-on` and
`context-chip`, the styles `tempo-share` and `score-help`, the sizes of the recording's screen (`record-…`), the library
(`library-…`), the draft (`draft-…`) and the falling notes (`fall-…`), and the tempo's bounds and ready values. Changed:
`size.topbar` 64 (was 52), `shelf-place` 244, `shelf-tempo` 108, `speed-popover` 470, `cue` 48 high, `typography.tempo` 24
and `behavior.speed-step`, now the metronome's marks. `ear-row`, `ear-shelf`, `again-button`, `onset-snap-time` and
`segment-step` are gone. Icons: 24 new (`back`, `compare`, `names-on`, `recog`, `sidebar`, `stopwatch` and others);
`speed` and `stopwatch` are one drawing. Nothing of it is on a screen with these copies: `tools/polka/token-holds.json`
keeps the changed values, and the icons `loopout` and `phrases`, at build 1.29's until the pull request that rebuilds the screen, and
the button back to the place at Andrei's 49 (29 December, 15:35Z).
The rules and the tokens of 2026-12-30 (the tokens' page is 1798653065-6ed1) add «Инструменты», the recording of oneself and
the motion of every change of the notes' look (TL-01…TL-04, brief rule 22) for build 1.34; part 10 of `behavior.ru.md` wins
over its older parts. Tokens: `size.record-plaque` 56, `size.tool-grip` 54, `motion.reflow` 500 ms and `motion.reorder`
150 ms are new; `motion.panel` (was 220 ms) and `motion.panels` (was 160 ms) are 360 ms with one curve, `easing`, which the
generator does not read yet. The icons did not change. Nothing of it is on a screen with these copies:
`tools/polka/token-holds.json` keeps the two times at build 1.33's until the notes move with the panels (#1500).
The same evening's rules and tokens (19:28Z; the tokens' page is 1798658456-a72f) add the stack of pieces and the button of
the sources (SP-01…SP-06; part 11 of `behavior.ru.md`, which wins over its older parts) and Andrei's seven answers. Tokens:
`size.stack-popover` 560, `size.stack-sign` 58 and `color.dark.context-chip` #574318, so the words on that plate are `ink`
in both themes. Icons: 4 new, `questions`, `stopka`, `stopka-dobavit` and `stopka-lezhit`. Of it only the dark plate is on a
screen with these copies; the answers and the stack come with builds 1.34 and 1.35.

The rules, the tokens and the icons of 2027-01-01 (canvas page «Единый вид», EV-01; parts 12 and 13 of the instruction) give the app one look and
win over every older paragraph here. Everything is `color.paper`; white (`color.raised`, with `shadow.raised` and a `color.line` frame) is only the
page of notes and what is pressed; `color.track` is a track and a press, `color.on` whatever is on, open or chosen, with no frame, `color.band`
only the chosen place on the notes. The former tones (`surface-2`, `surface-3`, `surface-selected`, `side`, `hair`, `border-soft`, `brass`,
`context-chip`, `question-bubble`, `ground`, `window`, `shelf`) keep their names in `tokens.json` with the new values, and the code no longer uses them
(`polka-kit.test.mjs`). Radii are 10, 12 and 18, the shelf's targets 60 high, the switch 52 × 32. `motion.stack` (380 ms) and the two curves of
`motion.panel` and `motion.reflow` are new.

| File | What it is |
| --- | --- |
| `kit-rules.ru.md` | The kit's rules (Russian, Andrei's document): colours and their roles, the dark theme, type, spacing and areas of the screen, components and states, marks in the notes, touch targets and gestures, accessibility and motion, portrait, what the canvas draws smaller than the kit |
| `behavior.ru.md` | The interface behaviour moved out of the brief on 2026-12-22 (Russian, from the kit's tokens page, copied 2027-01-01; check against the source where they differ; the edition of 2027-01-01 with the four new mechanics): part of the kit, below `kit-rules.ru.md`, which wins where they differ |
| `tokens.json` | Every value by name, in DTCG format: light and dark colours, the pen's palettes, fonts and text styles, spacing, radii, sizes, shadows, motion, opacity, behaviour's thresholds, steps and times. Units are iOS points |
| `icons/` | 126 icons, SVG on a 24 grid, stroke 1.75, colour from `currentColor`; the file name is the icon's name |

The kit beats the canvas on values; the brief decides behaviour; what none of them says goes to Andrei. The canvas, the
brief and the vision live in the project files, not here. Fonts (Golos Text, Old Standard TT, Caveat, Noto Music, all
SIL Open Font License) are added with the code that uses them.

Change these files only from a new version of the kit that Andrei hands over.
