// What a finger and the stylus do on the score, as the iPad app sets it (InputRules.swift; page-contract.ts `input`).

/** Who does what with one pointer (InputRules.swift, #479 item 18). */
export interface PointerRules {
    /** `touch`: the kit «Полка»'s gesture table (2.0's piece screen, selection-places.ts `PlaceRule`). */
    select?: "now" | "longPress" | "touch" | "none";
    tap: boolean;
    handles?: boolean;
    hold?: boolean;
}

/**
 * The rules for a finger ("touch") and the Pencil ("pen"), the place rule, and whether the iPad is used with a
 * stylus («Только Apple Pencil», INK-01: then the stylus in Select selects on the black line).
 */
export interface InputRules {
    touch?: PointerRules;
    pen?: PointerRules;
    places?: boolean;
    stylus?: boolean;
    /** Whether the place's edges show their rings; false only while the app hides them (kit «Лист на пюпитре»: the place's panel closed). */
    placeHandles?: boolean;
}
