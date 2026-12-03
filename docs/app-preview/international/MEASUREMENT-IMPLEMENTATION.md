# Measurement implementation — 1.7.11

Approval: task file 2026-12-03-international-growth.md, explicit user approval for measurement repair and review submission; no app release.

- `snippet_save_completed`: only new snippet creation, after repository/Core Data save returns successfully. No parameters; historical `add_snippet` remains an attempt and is not redefined. Edits/deletions/reorders do not count as new saves.
- `keyboard_snippet_insert_requested`: aggregate `count` + fixed `schema_version=1`, emitted by the main app on foreground. It is an insertion request, never a successful paste. Firebase adds its normal app/device metadata; this is not a claim of anonymous delivery.
- Explicit Settings opt-in defaults off. Separate from ATT or ads consent. Runtime Full Access is required for keyboard writes. Shared schema is only version/consent/count; no content, title, IDs, host app, text length, or insertion timestamp.
- App Group file uses a per-process mutex + cross-process flock and atomic replacement. Keyboard recording uses a nonblocking file lock: contention drops a diagnostic count instead of waiting. Settings changes and flush acquire the lock, so revocation discards pending counts and cannot race local emission. Count caps at 10,000. Unknown/corrupt schema fails closed and clears consent.
- Claim is persisted before the Analytics call; crash/SDK/network failure can lose counts. Best-effort, at-most-once locally, not exact accounting. Foreground country/time describes delivery, not the insertion's country/day. No extension Firebase dependency or networking.
- App Group availability or storage failures drop diagnostics and never block insertion. Without Full Access, measurement is absent but existing insertion remains unchanged. Secure-field/app restrictions on third-party keyboards remain.

Public App Privacy and policy must describe Product Interaction for Analytics and SDK metadata before the measurement build is submitted/distributed. The observed public page said Data Not Collected; this discrepancy is tracked in the rollout report. Policy text is prepared in lp/privacy-policy.html, not silently published as part of the app release.

Tests: default-off, no-Full-Access, opt-in batch, claim-once, revocation/reconsent, corrupt/unknown schema, cap/unavailable group, concurrent instances, persistence success/failure and deletion semantics. Separate-process harness claims one 500-request batch from two drainers with total exactly 500 and no revoked emissions. Simulator UI checks opt-in and save/recall. Physical-device full-access behavior and Analytics server receipts are reported separately, never inferred from unit tests.
