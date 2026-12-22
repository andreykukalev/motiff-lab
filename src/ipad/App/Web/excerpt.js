// The excerpt page's entry, as PolkaNotesExcerptView's page loads it: frames the bars the body names, by the kit's
// measures the stylesheet holds (excerpt.css), and gives the excerpt as a picture when Swift asks (PolkaExcerptPainter).
// The rules are TypeScript in Scripts/score/excerpt.ts.
import { frameBars, picture } from "../score/excerpt.js";

const kit = getComputedStyle(document.body);
frameBars(document, parseFloat(kit.getPropertyValue("--frame-pad")) || 0, parseFloat(kit.getPropertyValue("--frame-radius")) || 0);
window.excerptPicture = (width, height, scale) => picture(document, width, height, scale);
