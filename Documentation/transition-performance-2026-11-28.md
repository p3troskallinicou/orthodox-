# Section and card transition performance — 2026-11-28

## Implemented

- Athos TV no longer initializes its bundled catalogue synchronously in the view's store initializer. File reading and decoding run away from the UI executor. The immutable sorted video list is computed once.
- Homily catalogue decoding, merging, grouping and the audio/speaker index are prepared off the UI executor. Audio discovery reuses that index instead of repeatedly filtering/sorting the whole library during view updates.
- Gerontikon bundled/cache decoding and cache writes run off the UI executor.
- TV posters, series covers, audio covers, saint-saying photographs and notebook book/photo previews reuse a bounded prepared-image cache. Image preparation and notebook image reads run on a serial worker actor. Cache eviction remains recoverable; cancelled views do not publish outdated images.
- The immutable liturgical repository, bundled Scripture and base liturgies have thread-safe, per-launch caches. The dated reader and Today service feature assemble their content off the UI executor and discard cancelled results.
- Original crops, aspect ratios, overlays, colours, typography, navigation transitions and animation timings are retained. No animations were removed.

## Validation

- Simulator Debug build: passed, `/tmp/klimax-transitions-performance.log`.
- `node Scripts/test-transition-workloads.mjs`: production actor/index logic exercised with deterministic inputs; asserts off-main image preparation, concurrent cache reuse, file preview reuse, eviction recovery, missing images, and unchanged audio filtering/order.
- `node Scripts/test-athos-series.mjs`: passed; the outdated home-carousel source assertion was updated to the existing home component. Catalogue/content assertions remain intact.
- `node Scripts/test-athos-hero-posters.mjs`: passed; all 11 original poster hashes and geometry preserved.
- `node Scripts/test-athos-player-navigation.mjs`: passed.
- `node Scripts/test-saint-sayings.mjs`: passed.
- `node Scripts/test-notebook-sources.mjs`: passed.
- `node Scripts/test-home-widget-parity.mjs`: passed.
- `python3 Scripts/liturgical/test-runtime.py`: passed, including Sunday/weekday assemblies and dated readings.
- `git diff --check`: passed.
- Simulator interaction check: TV → Audio, opening/returning from TV and Audio series, and expanding/collapsing search. Poster rendering confirmed visually.

## Limits / follow-up

This is a correction of identified blocking work, not an FPS guarantee. Time Profiler eventually attached to the QA simulator process but the recording failed to finish within its requested duration and was terminated. No valid frame-time numbers or device benchmark are claimed.

The large prayer readers still use their original text layout. A lazy-layout experiment was not retained because long-distance search/navigation could not be validated reliably in the simulator. The simulator also showed a reader briefly appearing and returning to its category during that experiment; that observation is not treated as a verified performance improvement. Preserve the original reader/search behaviour until a separate, reproducible check is available.

No liturgical text, dates, artwork pixels, profile choices, backup branches, or production user data were changed by this pass.
