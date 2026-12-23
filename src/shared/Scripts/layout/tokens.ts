// A page's tokens, its CSS custom properties, as the page has them now, for what CSS cannot colour:
// drawing on a canvas. The theme can change while the app runs, so callers read the tokens when they draw.

/** A token's value on the element (the document by default), such as token("accent"); "" when it is not defined. */
export function token(name: string, element: Element = document.documentElement): string {
    return getComputedStyle(element).getPropertyValue(`--${name}`).trim();
}
