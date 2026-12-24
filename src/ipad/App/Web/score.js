// The score page's entry, as score.html loads it: the page itself is TypeScript in Scripts/score/ipad-page (compiled into
// the app as score/ipad-page/), typed by Scripts/score/page-contract.ts (decision record 0031, step 11).
import "../score/ipad-page/page.js";
globalThis.__trace = [];
globalThis.__put = (what) => {
    globalThis.__trace.push(`${Date.now() % 1e7}:${what.replace(/ /g, "_").replace(/,/g, ";").replace(/=/g, "-")}`);
    if (globalThis.__trace.length > 120) { globalThis.__trace.splice(0, 40); }
};
for (const type of ["pointerdown", "pointermove", "pointerup", "pointercancel", "lostpointercapture", "touchstart", "touchmove", "touchend", "touchcancel", "click", "keydown"]) {
    window.addEventListener(type, (event) => {
        const at = event.touches ? (event.touches[0] ?? event.changedTouches[0]) : event;
        const name = event.target?.className?.baseVal ?? event.target?.className ?? event.target?.nodeName ?? "";
        globalThis.__put(`${type}-${Math.round(at?.clientX ?? 0)}-${name}-${event.key ?? ""}`);
    }, { capture: true, passive: true });
}
