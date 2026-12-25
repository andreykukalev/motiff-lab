// The pictures page's entry, as PolkaPicturesPage loads it (`pictures.html`): the one function of the score page that
// draws bars as a picture, under the score page's own name (`window.motiff`); then it says «ready», which Swift waits for
// before it calls. The drawing is TypeScript in Scripts/score/ipad-page/page-pictures.ts.
import { excerptPicture } from "../score/ipad-page/page-pictures.js";

window.motiff = { excerptPicture };
window.webkit?.messageHandlers?.pictures?.postMessage("ready");
