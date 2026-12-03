# Privacy alignment for the measurement build

Observed 2026-12-03: public US App Store HTML `privacyTypes` says “Data Not Collected”. This conflicts with existing Firebase Analytics and the new operation events. Do not submit the new measurement build on the assumption that no-data-collected is accurate.

Minimum new measurement disclosure: Usage Data / Product Interaction, used for Analytics. The event payload contains no user content; Firebase automatically attaches app/device metadata and installation identifiers, so do not label the pipeline anonymous merely because custom parameters are counts. Review Identifiers / Device ID against the SDK configuration and declaration. Existing AdMob, RevenueCat, Crashlytics are unchanged and must remain accurately declared; do not remove existing disclosures or make unverified non-tracking claims.

Settings defaults off for keyboard counts, requires explicit opt-in and Full Access, includes Google/Firebase metadata explanation and a privacy-policy link. Main-app save-completion joins the existing main-app Analytics behavior. lp/privacy-policy.html contains the scoped Japanese/English policy addition; publication is not bundled with app release. ASC privacy declaration must be inspected/updated via the authenticated UI. If authentication or approval is unavailable, record that as a submission blocker.

References:
- https://developer.apple.com/app-store/app-privacy-details/
- https://firebase.google.com/docs/ios/app-store-data-collection
- https://firebase.google.com/docs/analytics/ios/configure-data-collection
