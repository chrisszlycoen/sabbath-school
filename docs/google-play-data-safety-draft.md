# Data safety preparation — owner review required

This is a technical evidence draft for the current Android testing build. It is
not a completed Google Play Data safety form. Internal-only testing is exempt
from that form; closed/open/production tracks require it. The account owner must
confirm the actual practices and final Console answers.

## First-party app behavior

- Personal notes, bookmarks, highlights, progress and preferences use local device
  storage. Recent reading history is cleared after two days. Device backup settings
  may affect local data; this is not an app-account synchronization feature.
- The app has no user-account creation or sign-in flow.
- Online requests send connection information and identifiers for requested public
  readings to the reading service. These requests may appear in operational and
  security logs. Confirm infrastructure/provider log retention and any additional
  collection before making the final declaration; do not mark all processing as
  ephemeral unless the actual logging behavior satisfies Google's definition.
- The selected town provides Sabbath times; precise device location is not requested.
- Selected pictures are used locally for verse images. Sharing sends the chosen
  content to the external app/service selected by the user. Private notebooks and
  reading history are not sent to the reading or text-processing service.
- Study summaries/translations send selected **published** lesson content through
  the backend to the text-processing provider. They do not send personal notes or
  user-written prompts. No general chat is offered.

## Google advertising SDK

The installed Flutter plugin is `google_mobile_ads` 9.2.0 and its default Android
dependency is `play-services-ads` **25.5.0**, plus User Messaging Platform 4.0.0.
The next-generation SDK option is not enabled. Only Google sample app/banner IDs
are used; no live monetization is configured.

Google's disclosure for this SDK version describes IP address, product/ad
interactions, diagnostics and device/account identifiers. Candidate Play data
categories therefore include approximate location (derived from IP), app
interactions, diagnostics/performance and device/other identifiers. Determine the
actual collected/shared categories, purposes, required/optional answers and
deletion handling using Google's instructions and the final build. Non-personalized
sample requests do not justify declaring “no data collected or shared”.

The public privacy policy explains this processing and links Google's privacy
information. Final declarations must account for both first-party service behavior
and SDK behavior, even though notes are local and test advertisements earn no revenue.

## Final checks in Console

Inspect the merged bundle permissions, SDK Index warnings and pre-launch report.
Answer the advertising-ID question from the actual bundle behavior and permissions,
not from the presence of an advertising library alone. Review the target audience
before choosing Families declarations or claiming suitability for children.

Confirm the public privacy page is reachable without signing in and matches the
app's behavior. Do not claim account deletion is implemented for an account system
the app does not have; explain local deletion and privacy contact instead.

Sources: [Play Data safety requirements](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en),
[Google Mobile Ads SDK disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure),
[prepare an app for review](https://support.google.com/googleplay/android-developer/answer/9859455?hl=en).
