# UI conventions

**Status (2026-12-15, 2.0 stage 1 cutover):** the interface these rules described (the redesign of 0018 and the screens
of versions 1.x) is deleted. The iPad's interface is the kit «Полка» (ADR
[0041](architecture/adr/0041-polka-interface.md)): its rules, tokens and icons are in [`design/polka`](../design/polka)
(`kit-rules.ru.md`, `tokens.json`, `icons/`, and `behavior.ru.md`, the behaviour moved there from the brief), its screens are the canvas «Полка», and its behaviour is the brief for the
implementation (`product/v20/` in the project files). What the sources do not say, Andrei decides.

Where the canvas and the kit's words differ on what a screen shows and where it stands, the canvas is followed until the designer corrects
the text; colours, sizes and shared components stay the kit's (Andrei, 2027-01-02: «Должно быть строго по макету»). On the notes' shelf:
the tempo's share stands alone, «0,7×», with no stopwatch and no brackets (the kit's «Темп»; the tempo's window keeps both, IN-22), and
what stands under the place, «Строка» or «звучит только ритм», is in the hand's face though the app says it (the kit's «Caveat»).

The product rules that outlive the old interface are in `CLAUDE.md` («Interface 2.0 «Полка»», «Conventions»): the UI only
displays music-core's output, anything inferred is marked as such, nothing covers the notes, and everything works with
AI off. The old rules are in this file's history.
