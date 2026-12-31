// The elements the draft's sheet is made of (draft-sheet.ts, draft-head.ts, draft-card.ts, draft-beside.ts, draft-chords.ts, draft-stand.ts).
import type { Box } from "./excerpt.js";

export function element<Name extends keyof HTMLElementTagNameMap>(name: Name, className: string): HTMLElementTagNameMap[Name] {
    const made = document.createElement(name);
    made.className = className;
    return made;
}

export function placed(className: string, box: Box): HTMLElement {
    const made = element("div", className);
    Object.assign(made.style, { left: `${box.x}px`, top: `${box.y}px`, width: `${box.width}px`, height: `${box.height}px` });
    return made;
}
