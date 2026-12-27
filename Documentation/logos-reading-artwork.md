# Logos object-shaped cards

The card itself carries the identity of the subject. Scripture is a burgundy Bible cover with a thin gold Orthodox cross, a spine, restrained foil rules and live Greek lettering. The Saints surface resembles a quiet icon panel; Saint Sayings uses a quotation sheet; Gerontikon uses a manuscript page; Bible Journey uses linen binding.

`LogosObjectSurface` combines five small, edge-to-edge material textures with native SwiftUI edge details. It does not place a pictured book or a photographic scene inside the card. Each Scripture book retains its real title, chapter count and opening verse, with distinct Greek cover lettering for all 79 bundled books. The chapter header uses the same cover language.

Materials are 768px JPEGs in `Klimax/Assets.xcassets/LogosMaterial{Leather,Gesso,Paper,Parchment,Linen}.imageset`. They were generated with the built-in imagegen tool and mechanically resized for the asset catalog. The original generated textures were near-white so the same material can adapt to light/dark appearance; Scripture applies its burgundy cover color in SwiftUI.

Artwork goes through the existing `PreparedCardArtwork` cache. Decoration is clipped to the background, ignores touches and accessibility, and uses no runtime blur. Shadow is confined to the background silhouette. The existing content, search, favorites, reading progress and course routes remain in place.

## Generation prompts

### Leather

Generate a photorealistic MACRO MATERIAL TEXTURE for a minimal iOS card. The entire rectangle IS the material. Fill the complete image edge to edge with only this surface: Very pale warm ivory bookbinding leather, fine restrained natural goatskin grain, entirely flat and clean. Tiny natural variations visible only at macro scale; sophisticated near-white surface, no large creases. Straight orthographic face-on view. Uniform soft diffuse daylight. Near-white monochrome, very low contrast, fine texture, no glare. This will be used as the actual surface of a UI card with live text on top. CRITICAL: Do NOT show an object sitting on a background, no book silhouette, no room, no scenery, no borders, no perspective, no shadow around an object, no icons, text or labels. Only edge-to-edge subtle photographic material, square 1024x1024.

### Gesso

Generate a photorealistic MACRO MATERIAL TEXTURE for a minimal iOS card. The entire rectangle IS the material. Fill the complete image edge to edge with only this surface: Pale ivory hand-smoothed gesso on an Orthodox wooden icon panel, very subtle fine brush texture and mineral surface, almost white, quiet warm neutral. No visible wood grain pattern, no cracks, no stains. Straight orthographic face-on view. Uniform soft diffuse daylight. Near-white monochrome, very low contrast, fine texture, no glare. This will be used as the actual surface of a UI card with live text on top. CRITICAL: Do NOT show an object sitting on a background, no book silhouette, no room, no scenery, no borders, no perspective, no shadow around an object, no icons, text or labels. Only edge-to-edge subtle photographic material, square 1024x1024.

### Paper

Generate a photorealistic MACRO MATERIAL TEXTURE for a minimal iOS card. The entire rectangle IS the material. Fill the complete image edge to edge with only this surface: Clean off-white cotton letter paper, extremely subtle natural paper fibres, calm matte surface, refined stationery. No spots, handwriting, creases or decorative patterns. Straight orthographic face-on view. Uniform soft diffuse daylight. Near-white monochrome, very low contrast, fine texture, no glare. This will be used as the actual surface of a UI card with live text on top. CRITICAL: Do NOT show an object sitting on a background, no book silhouette, no room, no scenery, no borders, no perspective, no shadow around an object, no icons, text or labels. Only edge-to-edge subtle photographic material, square 1024x1024.

### Parchment

Generate a photorealistic MACRO MATERIAL TEXTURE for a minimal iOS card. The entire rectangle IS the material. Fill the complete image edge to edge with only this surface: Very pale cream vellum manuscript page, extremely subtle organic parchment texture, almost white, archival and restrained. No ageing stains, tears, writing, yellow patches or rough edges. Straight orthographic face-on view. Uniform soft diffuse daylight. Near-white monochrome, very low contrast, fine texture, no glare. This will be used as the actual surface of a UI card with live text on top. CRITICAL: Do NOT show an object sitting on a background, no book silhouette, no room, no scenery, no borders, no perspective, no shadow around an object, no icons, text or labels. Only edge-to-edge subtle photographic material, square 1024x1024.

### Linen

Generate a photorealistic MACRO MATERIAL TEXTURE for a minimal iOS card. The entire rectangle IS the material. Fill the complete image edge to edge with only this surface: Near-white natural linen bookcloth, very fine evenly woven textile, warm silver-grey, minimal and uniform. No fabric folds, no seams, no wrinkles. Straight orthographic face-on view. Uniform soft diffuse daylight. Near-white monochrome, very low contrast, fine texture, no glare. This will be used as the actual surface of a UI card with live text on top. CRITICAL: Do NOT show an object sitting on a background, no book silhouette, no room, no scenery, no borders, no perspective, no shadow around an object, no icons, text or labels. Only edge-to-edge subtle photographic material, square 1024x1024.
