# Moving Orthodox+ progress to a new iPhone

This is a proposal for the next stage. The current build keeps progress on the device. Changing the interface language preserves the same saved records.

## Choosing how to sign in

| Option | New phone | Trade-off |
|---|---|---|
| Private iCloud storage | Use the same iCloud account and enable iCloud for Orthodox+. | Less account administration. Sharing would need a separate design, such as CloudKit invitations. |
| Manual transfer file | Export on the old phone and import on the new one. | Requires a recent export and careful handling of sensitive data. |
| Optional Orthodox+ account | Sign in on both phones with the same account. | Provides an identity for later invitations. Requires a secure service, ongoing maintenance, recovery, privacy controls and deletion. |

If shared goals are a priority, use an optional Orthodox+ account with Sign in with Apple. Keep reading, prayer, goals and tracking available offline without signing in. Sign in with Apple identifies the person. The app still needs a service to keep, retrieve and delete progress.

## First transfer

1. On the existing phone, show exactly which progress will be saved. Let the owner opt in and confirm which account will receive it. A later update can import existing history while that history is still available.
2. Reconcile pending widget actions and save listening progress before taking the first snapshot. Check the stored data version before reading. Leave the local copy intact on a failure.
3. If both phones have progress, show a preview of the merge. Import each existing record once, then keep stable identifiers for new changes. Preserve intentional undo, deletion, archived goals and repeated completions. Never add two copies of the same day's total together.
4. Verify the saved version by reading it back. Show the last successful save time. Test recovery on a clean install before suggesting that the old phone can be erased.
5. On the new phone, confirm the account, restore the verified records and rebuild the calendar, streaks and widgets. Ask for notification permission on that device. Keep separate accounts isolated across sign-out and deletion.

## Data to test

| Area | Existing records and expected behaviour |
|---|---|
| Daily and weekly goals | `StreakStore`, `today.dayPlan.v1` and `today.categories.v1`. Include active and archived goals, activity, manual counts, dates and custom categories. Keep days with no goals neutral and test missed weekly goals. |
| Reading and lessons | `ScriptureStore`, `PlayerProgressStore`, `ProgressionStore`, `CharacterProgressStore` and completed lessons. Keep the last marked chapter separate from the last visited one. Preserve the reader’s place even if they intentionally went back. |
| Collections | `SaintCollection`, `PersonalCollectionStore` and prayer practice days. Keep stable identifiers, earned dates, quiz history and favorites. Reuse the bundled images. |
| Listening | `MediaProgress`, homily progress and recorded listening activity. Store stable content identifiers and playback position. Reconcile pending changes before retrying an interrupted upload. |

Keep personal notes, confession entries, Diptychs, private prayers and contact details outside this first transfer. Leave downloads, device permissions, local file locations and widget snapshots on the device. Explain these exclusions before the owner opts in.

## Friends after recovery works

Start with private invitations and acceptance by both participants. Let each person select a predefined goal and explicitly share only its completion for the agreed period. Allow either person to end sharing and block or report misuse. Keep the individual’s history and all other goals private. Defer public profiles, chat and free-text sharing.

## Review preparation

Document data collection, retention and deletion in the policy and App Store disclosures. Apple lists religious beliefs among [sensitive information](https://developer.apple.com/app-store/app-privacy-details/). Evaluate what the service can actually see. Provide [in-app account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app/) including token revocation, and test that a device coming back online cannot restore a deleted account. Prepare review access under [Apple’s guidelines](https://developer.apple.com/app-store/review/guidelines/) and reassess moderation obligations before adding user-generated content.
