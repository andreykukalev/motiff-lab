// How the lanes come to another place and another scale (kit: 200 ms, fast first, then slower; none under Reduce Motion).

/** How long the lanes take to a place tapped while the sound stands, and to another scale, in ms; none under Reduce Motion. */
export const GLIDE_MS = 200;

/** How far a glide has come at a share of its time: fast first, then slower. */
export function eased(share: number): number {
    return 1 - (1 - share) ** 3;
}

export function stillness(): boolean {
    return matchMedia("(prefers-reduced-motion: reduce)").matches;
}

/** The scale on its way from the one shown before. */
export class ScaleGlide {
    private way: { from: number; since: number } | null = null;

    begin(from: number, to: number): void {
        this.way = from === to || from === 0 || stillness() ? null : { from, since: performance.now() };
    }

    end(): void {
        this.way = null;
    }

    runs(): boolean {
        return this.way !== null && performance.now() - this.way.since < GLIDE_MS;
    }

    /** The scale now, on the way to `to`. */
    scale(to: number): number {
        return this.way === null || !this.runs() ? to : this.way.from + (to - this.way.from) * eased((performance.now() - this.way.since) / GLIDE_MS);
    }
}
