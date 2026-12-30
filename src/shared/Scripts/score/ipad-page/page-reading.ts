// «Названия» of «Помощь в чтении» on the iPad's score page (brief 4.5.8; canvas IN-28): the names of the notes music-core
// gave (`reading.anchors`), written at their noteheads as an edition prints them (page-head-marks.ts). Which notes is
// Swift's (ReadingHelpModel); the page only draws where they are. The signs are page-signs.ts.
import type { PageCommands } from "../page-contract.js";
import { showHeadMarks } from "./page-head-marks.js";

/** The notes' names, each at its note: `names` by note id; none takes them all away. */
export function noteNames({ names }: Parameters<PageCommands["noteNames"]>[0]): void {
    showHeadMarks("names", (names ?? []).map((name) => ({ ...name, kind: "name" as const })));
}
