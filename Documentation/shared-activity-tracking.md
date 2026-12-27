# Shared task and goal progress

Implemented 2026-11-28–29. Existing goal/task identifiers and storage keys remain intact. No backup branches or tags were created.

## User behavior

- Today tasks use neutral surfaces and retain custom category symbols/emoji, plus optional per-task symbols/emoji. Completion still fills green.
- Today's add button opens an intent menu with three routes: **Μια εργασία**, **Έναν νέο στόχο**, **Από τους στόχους μου**. The menu has no fields, suggestions or category selector. The sheet expands when a route opens and returns to its compact height on Back to the menu.
- The task route saves only a planner item, including recurring items. The new-goal route explicitly creates a goal and links it to the selected day without navigating to You. Existing goals can be selected directly, with already-linked goals disabled.
- The task and goal editors show the title, recurrence choices, manual and automatic tracking sources, and optional note on a single page. The quantity follows the schedule, with episodes or minutes for Athos. Tap the icon beside the title to change it. Selecting an activity does not change the title or promote a task to a goal. Existing category metadata is preserved when editing older tasks.
- Adding an existing goal keeps a direct link to its record. Today and Goals show the same partial progress and completion. The goal can be edited from Today.
- Existing unlinked/manual tasks stay manual; their titles are not used to guess a source. Select the activity in their editor to enable automatic progress.
- Daily and selected-weekday goals count the selected day. Weekly goals accumulate across the local calendar week through the selected date. A manual check-in from Today adds one unit to the same goal shown in Profile.
- New weekly tasks appear on the weekday chosen when scheduling them. Each occurrence can be checked off manually or completed by one matching app activity. Previously saved automatic weekly tasks retain their whole-week tracking and quantity.
- Explicit manual completion can be undone. Undo never removes genuine app activity. Removing a task does not delete activity or the linked goal.

## Activity boundaries

| Activity | Completion evidence |
| --- | --- |
| Prayer | Explicit completion in the reader or morning/evening invitation. Separate sessions of the same prayer count; duplicate callbacks do not. |
| Prayer rope | Each complete cycle, including repeated uninterrupted cycles. Also contributes a prayer session. Persisted cycle identities prevent duplicate events on reopening. |
| Gerontikon | The current story's text has reached the end and remained visible for five seconds while the app is active. Preloaded/offscreen cards and fast swipes do not count. |
| Scripture | Existing end-of-chapter/short-chapter dwell rule, now using foreground reading time. Missing chapters, search and note sheets do not count as reading. |
| Bible Path | Existing completed-lesson event. |
| Athos Audio | Actual playback time, with content IDs and filters. Minutes use listening time; faster playback does not multiply minutes. An episode needs accumulated playback evidence for at least 90% of its duration; seeking to the end alone does not count. YouTube playback retains local resume progress only. It cannot advance goals or streaks. |
| Saints' sayings / biographies | Explicit **Το διάβασα** control within the reading surface. |
| Psalter / offices | Reader completion, also contributing a prayer session. |
| Liturgy text | Explicit read-complete control. Reading a text does not claim church attendance. |
| Church attendance, fasting, personal activities outside the app | Manual completion. |

Reading/lesson/media counts deduplicate the content ID per local day. Prayer sessions and rope cycles use stable occurrence IDs. Activity can contribute to several independent targets without being recorded repeatedly.

## Persistence and migration

`StreakStore` persists a source/day activity ledger independently of goals. Creating a goal after an activity uses the existing period's history. Legacy goal item sets seed the ledger, merging overlapping goals without duplicate items. Older listening seconds stay in their existing goal records because no reliable item identity was stored; new playback time adds to them. No previously unrecorded history is fabricated.

Listening writes/publications are batched at five-second intervals and flushed on pause, player teardown and app inactivity. Normal termination retains pending time; abrupt process termination can lose the last partial interval. Day boundaries use `Calendar.current`. Foreground activation refreshes date-sensitive views.

## Validation

- `Scripts/test-activity-tracking.mjs`: compiles production goal, activity and planner models with isolated preferences; repeated prayers, three stories, source coverage, filters, daily/weekly boundaries, manual undo, editing, persistence, migration, listening speed and seek-only completion.
- Existing day planner, custom category, prayer invitation, prayer rope and media-progress regression suites.
- Debug iPhone simulator build.

Automatic reading completion is a UI interaction heuristic, not proof of comprehension. Saints' sayings/biographies and long liturgical texts use explicit confirmation instead.

The Today menu and its three full-height destinations were checked on the iPhone 17 simulator, including returning to the compact menu. The goal editor was exercised with a weekly target of three Gerontikon stories. No test goals/tasks were saved. The 62 shared-activity checks and 44 planner checks pass; the Debug simulator build succeeds. Software-keyboard layout and a complete persisted create/edit UI flow were not exhaustively checked; persistence and shared progress are covered by the model checks.
