# Profile appearance artwork

The profile has its own `profile.backgroundFigure.v1` preference. It does not change Today or the app icon. Selection is previewed locally and persisted only with Apply; cancelling leaves the saved choice unchanged.

Christ reuses the existing `TodayChristContour` asset without modifying it. Four additional transparent PNGs were prepared with the built-in `image_gen.imagegen` tool, using that drawing as the style reference and the existing saint artwork as likeness references. They are devotional illustrations, not original historical photographs.

Final assets:
- `Klimax/Assets.xcassets/ProfileTheotokos.imageset/portrait.png`
- `Klimax/Assets.xcassets/ProfilePaisios.imageset/portrait.png`
- `Klimax/Assets.xcassets/ProfilePorphyrios.imageset/portrait.png`
- `Klimax/Assets.xcassets/ProfileIakovos.imageset/portrait.png`

## Generation prompts

### ProfileTheotokos

Create a production PNG illustration asset on a truly transparent background, portrait 2:3 composition. Match the graphite engraving style of the first reference (Christ): delicate dark charcoal pencil linework and crosshatching, light translucent graphite washes, clean alpha outside the figure, monochrome neutral gray, fine recognisable facial detail. A dignified Orthodox devotional upper-body portrait. Keep the entire head and shoulders visible, head near upper quarter, bust extends down and gently dissolves into sparse strokes at bottom. Face directed slightly toward the left of the canvas; figure centred within the asset. No opaque rectangle, no paper texture behind the figure, no scenery, no text, no border, no colored accents, no decorative glow. This will sit at the right of a mobile profile screen. Depict the Virgin Mary (Theotokos) as a traditional Orthodox veiled woman, serene solemn expression, mantle covering her head and shoulders, subtly bowed head turned toward the left. Modest traditional iconographic face and garments, no child, no added lettering. This is a new illustration, the supplied Christ image is solely a style reference.

References: `Klimax/Assets.xcassets/TodayChristContour.imageset/christ-contour.png`.

### ProfilePaisios

Create a production PNG illustration asset on a truly transparent background, portrait 2:3 composition. Match the graphite engraving style of the first reference (Christ): delicate dark charcoal pencil linework and crosshatching, light translucent graphite washes, clean alpha outside the figure, monochrome neutral gray, fine recognisable facial detail. A dignified Orthodox devotional upper-body portrait. Keep the entire head and shoulders visible, head near upper quarter, bust extends down and gently dissolves into sparse strokes at bottom. Face directed slightly toward the left of the canvas; figure centred within the asset. No opaque rectangle, no paper texture behind the figure, no scenery, no text, no border, no colored accents, no decorative glow. This will sit at the right of a mobile profile screen. Depict Saint Paisios. The second reference supplies his facial identity and monastic cap and veil. Preserve his distinctive slim face, nose, gentle expression and white beard accurately; head-and-upper-body portrait only, no walking stick, no hands. Remove all landscape.

References: `Klimax/Assets.xcassets/TodayChristContour.imageset/christ-contour.png`, `Klimax/Assets.xcassets/SaintSayingPaisios01.imageset/photo.jpg`.

### ProfilePorphyrios

Create a production PNG illustration asset on a truly transparent background, portrait 2:3 composition. Match the graphite engraving style of the first reference (Christ): delicate dark charcoal pencil linework and crosshatching, light translucent graphite washes, clean alpha outside the figure, monochrome neutral gray, fine recognisable facial detail. A dignified Orthodox devotional upper-body portrait. Keep the entire head and shoulders visible, head near upper quarter, bust extends down and gently dissolves into sparse strokes at bottom. Face directed slightly toward the left of the canvas; figure centred within the asset. No opaque rectangle, no paper texture behind the figure, no scenery, no text, no border, no colored accents, no decorative glow. This will sit at the right of a mobile profile screen. Depict Saint Porphyrios. The second reference supplies his Orthodox iconographic likeness, monastic cap and veil, full white beard. Keep his recognisable face. Head-and-upper-body portrait only; remove scroll, lettering, halo circle and gold background. Preserve the likeness in graphite drawing rather than colored icon painting.

References: `Klimax/Assets.xcassets/TodayChristContour.imageset/christ-contour.png`, `Klimax/Assets.xcassets/SaintSayingPorfyrios01.imageset/photo.jpg`.

### ProfileIakovos

Create a production PNG illustration asset on a truly transparent background, portrait 2:3 composition. Match the graphite engraving style of the first reference (Christ): delicate dark charcoal pencil linework and crosshatching, light translucent graphite washes, clean alpha outside the figure, monochrome neutral gray, fine recognisable facial detail. A dignified Orthodox devotional upper-body portrait. Keep the entire head and shoulders visible, head near upper quarter, bust extends down and gently dissolves into sparse strokes at bottom. Face directed slightly toward the left of the canvas; figure centred within the asset. No opaque rectangle, no paper texture behind the figure, no scenery, no text, no border, no colored accents, no decorative glow. This will sit at the right of a mobile profile screen. Depict Saint Iakovos Tsalikis. The second reference supplies his facial identity, cap, veil and long white beard. Preserve the distinctive narrow elderly face and eyes accurately. Head and upper torso only in graphite, simplify vestment into linework, no hands or candles, remove all room background and pictures.

References: `Klimax/Assets.xcassets/TodayChristContour.imageset/christ-contour.png`, `Klimax/Assets.xcassets/SaintSayingIakovos01.imageset/photo.jpg`.

