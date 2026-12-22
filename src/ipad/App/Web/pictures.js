// The pictures page's entry, as PolkaPicturesPage loads it (`pictures.html`, `pictures.html?dark` for the dark theme):
// the one function of the score page that draws bars as a picture, under the score page's own name (`window.motiff`),
// in the theme asked; then it says «ready», which Swift waits for before it calls. The drawing is TypeScript in
// Scripts/score/ipad-page/page-pictures.ts.
import { excerptPicture } from "../score/ipad-page/page-pictures.js";

if (location.search === "?dark") document.documentElement.setAttribute("data-polka-theme", "dark");
window.motiff = { excerptPicture };
window.webkit?.messageHandlers?.pictures?.postMessage("ready");
