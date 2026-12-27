# Prayer category cards and Biblical Journey

The Prayer landing page now offers four direct category cards. The section pages retain the existing prayer/search, date-based services, direct Kathismata and prayer-rope behavior. Their content starts below a native navigation bar instead of the previous overlay menu. The redundant Logos library introduction is removed.

## Artwork

The four assets below were generated using the built-in imagegen tool. Greek titles and the Psalter's Ψ remain native SwiftUI text. The Prayer card centers a subtly illustrated vigil lamp above its label. Services uses its own embroidered liturgical cloth. Psalter keeps the prior layout, Ψ and labels, replacing its material with an indigo cover; foreground contrast is adapted to the darker material. Biblical Journey uses a folded route chart. The previously approved linen prayer-rope card and its original knot/cross assets remain unchanged.

- `Klimax/Assets.xcassets/PrayerCardVigilIllustration.imageset/artwork.png`
- `Klimax/Assets.xcassets/PrayerCardVestment.imageset/artwork.jpg`
- `Klimax/Assets.xcassets/PrayerCardPsalterBlue.imageset/artwork.jpg`
- `Klimax/Assets.xcassets/LogosJourneyMap.imageset/artwork.jpg`

The PNG preserves transparency. The backgrounds are resized JPEGs. All image decoding uses the existing PreparedCardArtwork cache, and image layout stays confined to the clipped card background. There is no new runtime blur or repeating animation. Prayer and Journey adapt to dark appearance; the cloth and indigo covers retain their colors.

## Final prompts

### PrayerCardVigilIllustration

Use case: stylized-concept. Asset type: transparent cutout illustration for a minimalist Orthodox prayer app card. One small Orthodox vigil oil lamp, centered, front-facing and symmetrical: a softly rounded muted antique-brass bowl, simple deep burgundy glass cup and one tiny warm flame, three short fine chains meeting a small loop above. Gently stylized 3D editorial illustration, only SLIGHTLY cartoon-like, refined matte clay-like materials, soft simple forms with realistic proportions. Elegant and calm, fitting a premium native iOS app. Not photorealistic, not childish, not toy-like, no face or eyes, no heavy outlines, no glossy plastic, no ornate patterns. Keep only a very small restrained embossed cross on the brass bowl if needed, otherwise plain. Object centered within the square canvas, fill roughly 65 percent height and 40 percent width, leave balanced transparent margin all sides. Entire object and all chains visible. Isolated on genuinely transparent background. No wall, surface, backdrop, card, text, lettering, watermark, room, other objects, ground shadow or large glow. Soft neutral studio illumination.

### PrayerCardVestment

Use case: product-mockup. Asset type: original full-bleed background for one minimalist Orthodox Christian iOS navigation card. Refined photographic material realism, restrained museum catalogue art direction. Fill the complete rectangle edge to edge; this image is the card surface, not a card mockup sitting inside another scene. Absolutely no text, letters, numbers, UI, logos, border, rounded corners, collage or multiple designs. No busy scenery, no church interior, no people. Live Greek typography will be placed by the app. Portrait 4:5. Extreme straight-on macro photograph of very dark desaturated forest-green Orthodox liturgical vestment cloth, filling every pixel, with a single thin restrained gold embroidered equal-arm Byzantine cross in the upper right quadrant. Cross has simple flared tips, not ornate, about 20 percent image width. A narrow subtle gold embroidered seam follows the far right edge. Cloth is perfectly flat, very fine and matte, no folds, no repetitive brocade motifs, no shiny silk. Left and lower 65 percent are near-solid dark olive-charcoal cloth for cream typography. No book, no spine, no leather, no red, no imagery beyond the simple cross and textile.

### PrayerCardPsalterBlue

Use case: product-mockup. One minimalist Psalter COVER SURFACE for an Orthodox iOS app, portrait 4:5. The entire rectangular image IS the front face of a bound Psalter, cropped exactly to the cover edges, no book placed in a scene. Deep muted midnight indigo fine matte cloth, very subtle tight weave nearly invisible, soft and refined. At the extreme right edge only, a 4 percent wide strip of fine warm ivory page edges shows subtly, with a narrow muted antique-gold seam between the cloth and page edge. One very fine restrained gold rule horizontally near bottom, no enclosing border, no spine on the left, no ornaments or cross. All rest blank; the app will add a large Greek Ψ and its title as real text. Uniform straight-on orthographic lighting, no perspective, no diagonal shadows, no bright blue, no texture noise. No text, letters, music notation, illustration, room, props, ribbons, logos, or rounded corners. Minimal material realism.

### LogosJourneyMap

Use case: product-mockup. Original minimal full-bleed navigation-card surface for a Biblical learning journey, landscape 3:2. The rectangle itself IS a very pale warm ivory folded paper route chart, face-on macro photograph. Three shallow vertical fold creases, fine quiet paper, almost white, no stains. ONLY on the far right 30 percent: a single extremely fine desaturated bronze winding route, starting near bottom right and ascending in a soft S toward upper right, with three tiny outlined circular stops. The path is a simple conceptual learning route, not a map of real geography. The left 68 percent stays completely blank for live Greek title and subtitle. No contours, mountains, map labels, compass, text, letters, numbers, icons, scenery, decorative flourish, grids, book, wool or fabric. Uniform diffuse daylight, very restrained low contrast. Photorealistic folded paper material and fine printed route, no vector diagram feel. No outer frame, mockup card, rounded corners or multiple designs.

