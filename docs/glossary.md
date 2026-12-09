# The player's glossary

**Status (2026-12-09, v1.17 «Перед 2.0», the lead's baseline and glossary pull request):** current. «Где ещё звучит эта
гармония» and «Слушать подряд», «вальсовый бас», the step «D к …» of a secondary dominant, «Начать с классики» with «Об
источнике», «В библиотеке» and the tag «Классика», «Написать о проблеме» and «Скопировать» added. Before: 2026-12-09,
v1.18 «Сначала сам», plan item 8: The door and lens «Сам», «Ноты закрыты», «Открыть ноты», «Закрыть снова», «Здесь было
иначе», the names of the lens's hints and «пробовали сами» of the «Продолжить» card added; the doors are five. Before:
2026-12-08, v1.16 «Как сыграть», plan item 5: The rows of «Как сыграть» «Из каких кусков», «Где трудно» and «Как читать
эти знаки», the piece's door «Продолжить · …», the words of the «Продолжить» card's path line and the phrase's dot
«здесь вы работали» added; «выучено» never said of a place. Before: 2026-12-07, v1.15 «Путь фразы», plan item 6: the
piece map, «Знакомство», the doors on the shelf and the piece memo added; «Карта пьесы» replaces «ДНК пьесы»; «Понять» /
Understand is a door now, no longer a word never said. Before: 2026-12-05, v1.11 plan item 4, the lead's decision 8,
new.

One name for one concept, in Russian and in English, for every text the iPad shows: buttons, menus, hints, VoiceOver,
messages, the assistant's fixed texts. A new text uses these words; a word in «Never say» does not appear on the screen
(`tests/shared/glossary.test.mjs` checks the interface texts for the words of that column that their spelling alone tells apart, with the allowed places named there).
Each choice is what the screens said most in v1.10, the kit's names (`design/kit/docs/01-ux-concept.md`,
`02-design-system.md`) and the UI assessment of 2026-12-05 («Слишком много названий»). Icons: `docs/ui-conventions.md`.

## Things on the screen

| Concept | RU | EN | Never say | Note |
|---|---|---|---|---|
| The notes the app reads and plays, under the player's hands | ноты | notes, the score | партитура | «Ноты» in the view switch; the score is the selection surface |
| The roll of notes as bars of time and pitch | ролл («Ролл» as a heading) | piano roll | пиано-ролл, фортепианный ролл; EN pianoroll | The kit's EN name; RU short, as the screens said it most. In the bottom shelf only (Andrei, 0.8 finding 7) |
| The line that shows where playback is | указатель | playhead | курсор, плейхед, курсор воспроизведения; EN cursor | The kit's EN «playhead»; «указатель» was the most used RU word |
| The music the player marked out | выделение (выделить) | selection (select) | фрагмент | The music inside it is «отрывок» / "passage" |
| A phrase, as music-core finds or the player starts it | фраза | phrase | | «Вся фраза» / "Whole phrase" |
| A place in the notes | такт 7, доля 2; такты 7–10; затакт | bar 7, beat 2; bars 7–10; pickup | 7.2 or 0.3 for a place; EN measure | The lead's decision 7; `BarBeat.words`, `barsText` |
| Playing a passage again and again | Цикл | Loop | петля, повтор | |
| One pass of the looped passage, from its start back to its start | круг («каждые 2 круга») | time round ("every 2 times round") | повтор (that names Цикл) | What the loop's tempo ramp counts (v1.13) |
| The pace rising by itself as the loop goes round | Постепенно ускорять | Speed up gradually | разгон, тренажёр | In Цикл's menu, Цикл held (v1.13): «с 70 % до 100 %, +5 % каждые 2 круга» |
| The passage large, alone on the screen | Фокус | Focus | Развернуть; EN Expand (as a button) | From the selection's actions and the roll's head; back with «К странице» or «Свернуть» |
| The player's own version of a piece | черновик | draft | | Not «версия», which is the guitar version or another version of the notes. A draft's «места», «варианты», «приёмы» are its own words (ADR 0034) |
| Notes the app read from a PDF, photos or a recording | распознанные ноты; «Ноты распознаны со страниц», «… по записи» | recognised notes; "Notes recognised from pages", "… from a recording" | | Never shown as imported fact (`CLAUDE.md`); the library's quiet mark (v1.13) |
| What the player wrote on the notes: ink, margin notes, highlights, fingers | ваши пометки | your marks | | The library's quiet mark; the drafts' is «Черновики» / "Drafts" (v1.13) |
| What the notes were made from | Источники | Sources | слои (for Sources) | One of them is an «оригинал» / "original": a PDF, scan, recording or file |
| The views of one piece | ноты, PDF, запись | notes, PDF, recording | | The switch between them reads «Показать» / "Show" to VoiceOver, not «Вид» |
| What the app found about the music | Инсайты | Insights | «Исследовать»; EN Explore | One stream, no tabs. The doors «Понять» and «Как сыграть» open it (below) |
| The lens of Insights on learning the passage | Как сыграть | How to play | | Its first filter chip (v1.15): what it is made of, where the passage is heard again, the hands, where it is hard, the fingers, slowly, the signs (v1.16) |
| What each hand plays in the selection, the first row of «Как сыграть» | Из каких кусков | What it is made of | | v1.16: a line a figure, bars with the same figure together, «Левая: разложенный аккорд вверх, по аккорду на такт: Am → E → Am»; at most four lines; «Руки определены приложением: проверьте» / "Hands worked out by the app: check them" where they are a guess |
| A left hand's bass note on the beat, then the chord above it twice, a figure of «Из каких кусков» | вальсовый бас («вальсовый бас (бас, потом аккорд дважды)») | waltz bass ("waltz bass (a bass note, then the chord twice)") | | v1.17: in 3/4 and 3/8 over a bar, in compound time over each beat group; with the chord moves as the other figures |
| Where the selection needs work, a row of «Как сыграть» | Где трудно | Where it is hard | | v1.16, in place of «Прыжки» / "Jumps": the map's «Где работа» on the selection (fast runs, a hand's travel, jumps, dense chords, three against two), each place by its role in the form; «Медленно здесь» / "Slowly here" loops a place speeding up |
| The signs drawn in the selected bars, the last row of «Как сыграть» | Как читать эти знаки | How to read these signs | | v1.16: a line a sign, what it is and how to play it; six, then «Ещё N» / "N more" |
| The lens of Insights on finding the passage by ear before reading it | Сам | On your own | | v1.18: its chip first while the door «Сам» has closed the notes; the advice «Послушайте, не играя, и напойте…», «Целиком» / "Whole", «Медленно», «Правая», «Левая», «Закрыты: обе руки · правая · левая» / "Closed: both hands · right · left", the hints, «Открыть ноты» |
| The hints of «Сам», closed rows opened one at a time, from the lightest | Куда идёт мелодия, Ритм, Первая нота, Тональность и дом, Аккорды, Из каких кусков, Сначала проще, В ролле, Правая рука, Левая рука | Where the melody goes, Rhythm, First note, Key and home, Chords, What it is made of, Simpler first, On the roll, Right hand, Left hand | | v1.18: a hint opened stays opened at its place on this iPad and is never counted; one that draws on the notes is drawn again only with «Показать в нотах» / "Show on the score" |
| The selected notes hidden by «Сам», the staves, bar numbers and the player's marks left | ноты закрыты («Ноты закрыты»); закрыть ноты | notes closed ("Notes closed"); close the notes | | v1.18: what VoiceOver says of a bar with closed notes; they belong to the selection and open with another one, concert mode, another key or view |
| The map of the whole piece | Карта пьесы | Piece map | ДНК пьесы; EN Piece DNA | Its key, metre, harmony, form and where the work is (v1.15, «ДНК пьесы» until then). The piece's door on the shelf with nothing selected |
| The map's first band, and the line on a piece's first open | Знакомство | Getting to know it | | The piece understood before its phrases (v1.15) |
| How much work the piece holds and where | Где работа | Where the work is | | The first row of «Знакомство»: one verdict, at most three places, each named by its role in the form («Середина раздела B»), its bars after it; in the line on the first open «Работа:» / "Work:" |
| The chords as they follow one another, by sections | Ходы гармонии | Harmony's moves | | «Am → E → Am · T → D → T», in place of a bare list of chords (v1.15) |
| A secondary dominant as a step of a move: the dominant of the chord it leads to | D к … («A7 → Dm · D к iv») | D of … ("A7 → Dm · D of iv") | | v1.17, in place of «I7 → iv»: in «Ходы гармонии», the memo's «Гармония:» and «Где ещё звучит эта гармония»; one place builds the steps' text |
| Where else the piece plays the selection's chord move, a row of the «Понять» stream | Где ещё звучит эта гармония | Where else this harmony is heard | | v1.17: «Am → E → Am · T → D → T звучит ещё 6 раз.» / "… is heard 6 more times.", each place by its role in the form, «в ми миноре» where in another key; «…: этот ход больше нигде не звучит.» / "…: this move is heard nowhere else."; «здесь первые 8» / "the first 8 here" |
| The places of that row heard one after another | Слушать подряд | Hear them in turn | | v1.17: each place once with a short pause; «Стоп» / "Stop" while it plays; a touch of the notes stops it |
| The piece in a few lines atop the Contents | памятка пьесы («Памятка» as a heading) | piece memo ("Memo" as a heading) | | Key, metre and tempo, the harmony, the form, the work; «Вся карта» / "Whole map". One line of it on the «Продолжить» card |
| Where the player worked last, the line under the memo's on the «Продолжить» card | «{место}: {что сделали}. Дальше — {дверь}» | "{place}: {what was done}. Next: {door}" | | v1.16: «Середина раздела A: разбирали, как сыграть. Дальше — понять», the place's full name; «…: перешли дальше.» / "…: moved on." once every door was passed. What was done: «послушали», «разбирали, как сыграть», «разбирали, как устроено», «сделали своё», «перешли дальше» / "listened", "worked on how to play", "looked at how it is built", "made it yours", "moved on"; the next door: «послушать», «как сыграть», «понять», «сделать своё», «следующие такты» / "listen", "how to play", "understand", "make it yours", "the following bars" |
| «Сам» passed at a place, in the «Продолжить» card's line | пробовали сами; the next door: попробовать самим | tried it on your own; the next door: try it on your own | | v1.18: «Середина раздела A: пробовали сами. Дальше — как сыграть» / "Middle of section A: tried it on your own. Next: how to play" |
| A phrase in whose bars the player worked: a quiet dot at its number | здесь вы работали | you worked here | выучено, освоено; EN learned, mastered | v1.16, said to VoiceOver after the phrase's name; the dot tells where, never how well |
| The pieces the app carries, added to the library with a tap | Начать с классики | Start with the classics | | v1.17: on the first-launch page, under a small library and in «Добавить пьесу»'s menu; Für Elise is «Начать с «К Элизе»» |
| Where a carried piece's notes come from: ⓘ on its card | Об источнике | About the source | | v1.17: the edition, «По изданию» / "Based on", «Набор» / "Typeset by", «Лицензия» / "Licence" and «Страница издания на Mutopia» / "The edition on Mutopia" |
| A carried piece whose copy is in the library: its card's mark | В библиотеке | In your library | | v1.17: a tap then opens that copy |
| The tag a carried piece is added with | Классика | Classical | | v1.17: in the language of the moment it is added; the player's to change like any tag |
| The AI that answers about the music (Pro) | Ассистент; «Продолжить в чате» | Assistant; "Continue in the chat" | наставник, помощник, API | It sends to «сервер Motiff Lab» / "Motiff Lab's server", which relays to the AI (below) |
| How the fingers play the notes | аппликатура | fingering | пальцовка | Apart from «Руки» / "Hands", which hands sound |
| The key the notes are in | тональность | key | ключ (that is the clef) | Chord symbols in Latin letters (C, Am, G7) in both languages are correct. Its control is «Тональность» on the bottom shelf (v1.13): «Тональность: ля минор», moved «ля минор → си минор»; back with «Как написано» / "As written" |
| How fast the notes play | темп; скорость игры (the percentage) | tempo; playback pace | | The shelf's tempo reads as the score marks it («♩ = 92»), with no piece tempo «Темп 100 %» (v1.13) |

## Controls and modes

| Concept | RU | EN | Never say | Note |
|---|---|---|---|---|
| The modes of the score | Навигация, Выделение, Перо | Navigate, Select, Pen | | One mode button in the top bar; the roll has its own «Навигация | Правка нот» |
| The pen's tools | Карандаш, Маркер, Закрасить такты, Ластик | Pencil, Highlighter, Colour bars, Eraser | | |
| The top bar's menu of how the page shows | Вид | View | | «Вид страницы» and the layers |
| How the pages turn and how large they are | Вид страницы | Page view | | «По страницам» / «Лентой» |
| Only the pages, nothing else on the screen | концертный режим | concert mode | | |
| The instrument the notes are shown for | Инструмент | Instrument | | Piano or guitar and their settings; the key is the shelf's «Тональность» since v1.13 |
| The top bar's last menu | Ещё | More | | The selection's own is «Ещё…» on the shelf |
| The selection's actions | действия выделения (in the bottom shelf) | the selection's actions | меню выделения, selection menu | No menu floats over the notes since v1.11; since v1.15 the doors, with the rest in «Ещё…» |
| The doors on the shelf: what to do with the selection | двери: Сам, Как сыграть, Понять, Своё, Дальше | the doors: On your own, How to play, Understand, Make it yours, Next | | v1.15, the same on two bars or sixteen; «Сам» first since v1.18, not on a guitar version. With nothing selected the piece's: «Карта пьесы», «С фразы N» / "From phrase N", or «Продолжить · …» (below) |
| The piece's door to the place worked at last | Продолжить · середина A | Continue · middle of A | | v1.16: in place of «С фразы N» once the piece remembers a place; the place's short name on the shelf, the full one to VoiceOver («Продолжить · середина раздела A» / "Continue · middle of section A"); without a form its bars («такты 9–12») |
| The door to find the passage by ear first | Сам | On your own | | v1.18: closes the selection's notes and opens Insights on its lens «Сам»; passed only by «Открыть ноты» |
| Showing the notes closed by «Сам» again, to check | Открыть ноты | Open the notes | | v1.18, the lens's primary button; then «▶ Эти ноты» / "These notes", «Медленно здесь» / "Slowly here", «Здесь было иначе», «Закрыть снова» |
| The same notes closed again, to play from memory | Закрыть снова | Close again | | v1.18, after «Открыть ноты»; no hint drawn |
| The player marking where they played it otherwise | Здесь было иначе | It went otherwise here | | v1.18: the Pen on with «Закрасить такты» in amber; the app marks nothing |
| The door to learn the passage | Как сыграть | How to play | | Insights on its lens «Как сыграть» |
| The door to what happens in the passage | Понять | Understand | | Insights on every lens; the stream keeps its name «Инсайты» |
| The door to the player's own take | Своё | Make it yours | | «Попробовать» / "Try", «Другая тональность» / "Another key", «Черновик» / "Draft" |
| The door on to the next bars | Дальше | Next | | By the selection's own length: «Следующие 2 такта» / "Next 2 bars", «Вместе со следующими 2 тактами» / "With the next 2 bars"; on a phrase «К фразе 4» / "To phrase 4" |
| The service that reads PDFs, photos and recordings | сервер распознавания | scan server | homr, copisteria and other engines, outside Settings | Motiff Lab's hosted one is «сервер распознавания Motiff Lab» / "Motiff Lab's scan server", never the bare «сервер Motiff Lab». Named only where a file goes (privacy), where it fails, and in Settings, where the player sets it |
| The server that saves projects online and relays a question to the AI | сервер Motiff Lab | Motiff Lab's server | API | Not the scan server: one phrase names one server. Only the saving, account and assistant texts name it (`tests/shared/glossary.test.mjs`) |
| Where scans go, one line in Settings · «Аккаунт» | Распознавание: сервер распознавания Motiff Lab; свой сервер распознавания, <host>; выключено | Recognition: Motiff Lab's scan server; your own scan server, <host>; off | «Распознавание: сервер Motiff Lab» (that is the other server) | v1.13 plan item 4. Only the own server and «выключено» say where the address is set |
| The part of Settings · «О приложении» for testing recognition: the scan server's address and the engine | Для проверки | For testing | Экспериментальное, Для разработчиков | v1.13 plan item 4: hidden until a long press on the version, kept on this iPad. Since v1.13 it is the Settings' place that names the engines and where the player sets the scan server; a text pointing there says «Настройки: «О приложении» → «Для проверки»» / "Settings: About → For testing" |
| A letter about a problem, from Settings · «О приложении» | Написать о проблеме | Report a problem | | v1.17: the subject «Motiff Lab {версия}: проблема» / "Motiff Lab {version}: a problem", «Что случилось? Опишите здесь:» / "What happened? Describe it here:" |
| Putting the letter on the clipboard where Mail is not set up | Скопировать, then «Скопировано» | Copy, then "Copied" | | v1.17, on the letter's sheet |

## Words for the hands

| Concept | RU | EN | Never say | Note |
|---|---|---|---|---|
| A short touch | коснитесь; нажмите (a button) | tap | щёлкните, щелчок; EN click | |
| Moving a finger or the Pencil | проведите, потяните, ведите | drag, swipe | наведите; EN hover | |
| A finger held | удерживайте | hold | | |
| A keyboard's keys | the key's name (Пробел, Esc, ← →, Shift with an arrow) | the same | Shift-click, «Shift и щелчок» | Only where the key works on the iPad (a hardware keyboard), and only in hints |

## Internal words, never on the screen

music-core, facade, API, homr, copisteria, Verovio, MSAL, JSON, a key or file name. A message that has none of the
app's own words says what happened in the player's words («Приложение не получило ответа.»). Settings' section where the
player sets the scan server and picks its engines may name them, plainly, and so do the licences in Settings · «О
приложении» (v1.12), which name each work as its licence asks.
