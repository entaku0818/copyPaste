# ClipKit keyboard reuse measurement — design only

This is a proposed change, not applied to product code. No product build/release containing this proposal exists.

## What is missing

- `KeyboardViewController.snippetCardTapped` expands the selected snippet and calls `textDocumentProxy.insertText`, then writes a local debug log `paste: snippet` to the App Group. It sends no Analytics reuse event.
- Existing `copy_item` measures main-app history copying. `add_snippet` is emitted when the reducer appends a snippet, before the asynchronous store save completes. Neither proves a keyboard insertion nor successful durable saving.
- `insertText` returns no success receipt. Therefore any instrumented keyboard operation must be named **insert requested**, not paste success. A UI test can verify inserted text in a disposable test host, but production Analytics cannot safely inspect the host text to confirm it.
- Existing debug logs contain timestamps, types, and sometimes text length. Do not export those logs as Analytics or scrape them into a new event pipeline.

## Proposed minimal changes (not applied)

| Future location | Smallest proposed change |
|---|---|
| Shared `KeyboardUsageCounter` (new, app + extension target membership) | Store only a consent-gated cumulative count of `snippet_insert_requested` in a separate App Group file. No text, title, snippet ID, host app, input context, text length, keyboard keystrokes, user ID, exact insertion time, or clipboard contents. |
| `KeyboardViewController.snippetCardTapped` | After calling insertText, increment the counter only if measurement consent is true and `hasFullAccess` permits shared-container writing. Never request broader access just for measurement; default off. Failure to write must not block insertion. |
| Main app foreground observer | If consent is still true, read/drain a bounded pending delta and emit one `keyboard_snippet_insert_requested` aggregate with `count` and fixed `schema_version`. Use the main app's existing Analytics instance; do not embed Firebase/network code into the keyboard. |
| Existing snippet save effect | Add a distinct `snippet_save_completed` event only after Core Data save succeeds; do not reinterpret historical add_snippet as save success. A first-install success flag may prevent repeated first-success events; reinstall resets it and must remain distinct from ASC account-based first-time downloads. |
| Consent / privacy copy | Explain optional anonymous operation counts, delayed main-app delivery, access requirements, and how to opt out. Turning off clears pending counters. No new privacy permission prompts during this production task. Review App Privacy disclosures before any shipping implementation. |

Pseudo-diff, intentionally not an applicable patch:

```swift
// extension: AFTER insertText(...); no inserted text is passed to the counter
if hasFullAccess && sharedMeasurementConsent {
    KeyboardUsageCounter.increment(.snippetInsertRequested)
}
// main app: optional foreground flush; NEVER export KeyboardLogger entries
if measurementConsent {
    let delta = KeyboardUsageCounter.prepareBoundedDrain()
    analytics.logAggregate("keyboard_snippet_insert_requested", count: delta)
}
```

An App Group alone does not make `UserDefaults += 1` cross-process atomic. A small versioned JSON counter file with a shared file lock and atomic replacement is a candidate. Keep **total** and **claimed** counters in one transaction so recording and draining cannot race. Reset/overflow/corrupt data must drop measurement safely. Do not add persistent per-user identifiers. Batch only operation counts; no usage content.

GA4 logEvent provides no delivery acknowledgement. Claiming before logEvent provides at-most-once local delivery with possible loss on crash; claiming after logging risks duplicates. Pick and document **at-most-once best-effort** for aggregate diagnostics rather than claiming exact accounting. A main-app foreground event's GA4 country/time is the flush location/time, not the keyboard use location/time. Do not call this an acquisition-country or true insertion-day retention metric.

Without Full Access, shared-container writes may be unavailable. That path must continue to work without measurement and appear as a known coverage gap. Do not assume setting RequestsOpenAccess=true means the user granted it. Do not programmatically open the main app to send a measurement event.

## Verification plan for a future approved implementation

1. Unit checks: no-consent and revoked-consent produce no stored or emitted counts; malformed/corrupt file fails closed; overflow caps; two processes do not lose or duplicate claims under file locking.
2. Privacy assertions on serialized payload: allowed keys only `count`, `schema_version`; reject body/title/UUID/context/length/time or host-app fields. Use only dummy content in tests.
3. Dedicated Simulator + device: snippets insert with Full Access on/off; no prompt or network dependency on insert; revocation clears pending counts. Verify keyboard restrictions in secure fields and apps that disallow third-party keyboards; do not advertise universal support.
4. Receive evidence: optional-consent test session in Firebase DebugView / BigQuery, one aggregate count matching the local test batch; record schema, app version, device, and test time. Do not route a test-only event into production outcome claims. No such new receive evidence exists in this task because code was not changed.
5. Compare first-success main-app cohorts and keyboard aggregate coverage separately. D1/D7 needs firstSessionDate-aligned daily cohorts with mature observation windows, missing rows/thresholds shown, and no division of monthly sessions by new downloads.

## Official platform constraints consulted 2026-12-03

- https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard
- https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html
- https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/CohortSpec

The shipping extension requests open access and declares App Group `group.com.entaku.clipkit`. These declarations do not replace runtime permission or user consent. This design requires its own implementation approval, device validation, privacy review, and app submission before it can change production telemetry.
