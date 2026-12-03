# Approved ClipKit international assets

Originals: en-US 22-second MP4/poster, de-DE/ko/zh-Hant 5 iPhone + 5 iPad PNGs each. These are source deliverables, not app archives. image-manifest.json records original output absolute paths, dimensions and SHA256. Files are identical under this directory.

The scripts and source test fixtures reproduce the local production workflow into build/international-rollout. See ../INTERNATIONAL-ROLLOUT.md for capture, test, privacy and submission evidence. Temporary fixture Swift files are copied into the test targets only for screenshot/capture generation and removed afterwards; never copy them into product targets.

Render: python3 build/international-rollout/scripts/render_en.py (requires raw-en.mov in the local output; raw capture and xcresults remain local). Captions and cut times are in timeline-en.json. Raw capture is reproducible through sources/InternationalAssetUITests.swift on the dedicated disposable Simulator. Generated localized fixture definitions and translations are preserved in sources/ and translations.json.

API scripts require the account’s existing ASC credentials via memo/scripts/get_appstore_analytics.py. No credentials, signed upload URLs, binaries, xcarchives, private test IDs or raw logs are included here.

## Restore scripts to their production paths

Run from the repository root. Capture/render scripts retain the original `build/international-rollout/scripts` path contract; copy `sources/`, `scripts/`, `translations.json` and `timeline-en.json` there before reproduction. Release/API scripts retain `build/international-release`; restore those helpers and the necessary non-secret evidence JSON there. Existing local output already contains these files.

ASC upload/notes/submission scripts mutate a draft. They are evidence and reproducibility sources, not an instruction to rerun them without the applicable approval. `submit_review.py` checks local prerequisites and GET releaseType=MANUAL, and intentionally has no release request. API uploads can return success before asynchronous processing; always read back processing, order and poster.
