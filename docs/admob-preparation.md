# Advertising and privacy preparation

Status: disabled in production, 4 December 2026. The official `google_mobile_ads` Flutter package is installed with Google's test app/unit identifiers. The book reader mounts a guarded footer; it occupies no space and makes no requests until all page-specific review gates pass. Release builds cannot initialize the ads SDK or request ads, even if a remote setting changes. No app-open/interstitial ads or real publisher identifiers were added.

## Implemented gates

`AdEligibility` requires exactly one actual content language (`en` or `fr`), content present, rights approved for advertising, placement approval, audience review and policy review. It rejects Kinyarwanda, Kiswahili, mixed/unknown content languages, personal material and empty/loading states. Interface language alone never grants eligibility. Consult the [current Google language list](https://support.google.com/admob/answer/9727) before any monetization change.

`AdsController` also requires a debug test build (`ENABLE_ADMOB_TESTS=true`), Android/iOS, remote enablement and UMP `canRequestAds`. Requests use non-personalized mode, G content rating, and test banners. They send no reading-history, notebook, content URL or religious keyword parameters. No placement has been approved yet, so this code currently makes no ad requests.

The `PolicyBanner` removes banners when another route covers the reader or the app backgrounds, and re-evaluates on resume. Stable parent rebuilds do not repeatedly reload the same banner. Tab, page and language changes deactivate controllers; a new page supplies its own placement key. Generation tokens discard stale loads and stale remote responses. Remote control refreshes every 30 seconds, expires after 60 seconds and fails closed. Provider errors leave reading available. The footer requires the rendered page's advertising placement, policy and audience approvals as well as matching book/app languages and authorized content. No supplied page has been granted advertising approval in this change.

Four controller tests exercise the real Flutter SDK method-channel contract with a simulated native side: UMP precedes initialization, the official test banner and non-personalized request are correct, denied consent/remote kill prevent requests, and late responses cannot re-enable ads after a blocked language change. The full app suite passes with `ENABLE_ADMOB_TESTS=true`. This verifies integration logic, not receipt of a real ad on a device. Real device/network testing remains required before monetization.

`GET /api/ads/config` is never cached and defaults to `{disabled:true,testEnabled:false,productionEnabled:false}`. `ADS_EMERGENCY_DISABLED=true` is the operational kill switch; `ADS_TEST_ENABLED` only permits eligible debug test builds when the kill switch is explicitly off. Production eligibility remains hard-disabled in both client and response. This must never be used to show different behavior to reviewers.

## Privacy and Data safety draft

Settings contains a compact four-language explanation of local notes/history, online connections, Groq study aids, sharing and disabled ads. It is an in-app explanation, not a completed published privacy policy.

| Data/feature | Current flow | Release review needed |
| --- | --- | --- |
| Notebooks, saved passages, highlights, preferences, reading progress | Device preferences; not submitted to Groq/ads | Confirm Android/iCloud backup behavior and the existing web account feature separately |
| Recent reading history | Local; expires after two days | Do not turn this into an advertising audience or send it to a provider |
| Online reading/study requests | App backend sees IP/network information, requested resource and language | State actual host/controller identity, log retention, security and contact details |
| Groq study aids | Backend sends published source text and requested output language; backend credential stays private | Confirm provider terms/retention for the actual Groq account; permission for source processing/translation; AI disclosure/reporting policy assessment |
| Sharing | OS share sheet sends selected text to the user's chosen destination | Scope quotation/sharing permission and disclose chosen external service behavior |
| Ads SDK | Installed, no requests from current app; measurement initialization delayed | Audit merged manifest and bundled SDK behavior before completing Play forms |

Do not select “no data collected/shared” in Play Console based only on local notebooks. Review all existing app/web/server flows and the actual release SDKs. If advertising is later enabled, [Google's SDK disclosure guidance](https://developers.google.com/admob/android/privacy/play-data-disclosure) describes categories including IP address, interactions, diagnostics and device/account identifiers, depending on configuration. Non-personalized advertising can still involve data processing and consent requirements. Publish an accessible privacy policy with the app/developer identity and contact, actual purposes/recipients/retention/deletion, provider links and complaint/reporting route. No contact, retention promise or legal basis has been invented here.

Before monetization, configure UMP privacy messages and an accessible privacy-options/revocation entry point where required; test consent regions and under-age/child-directed handling against the chosen target audience. Do not infer that a Christian reading app is child-directed or adult-only. Audience approval remains false until decided. See [Flutter UMP guidance](https://developers.google.com/admob/flutter/privacy).

## Separate sample-ad device installer

`mobile/tool/build_ad_preview.sh` builds a release-signed Android sample-ad diagnostic using the separate `lib/main_ad_test.dart` entry point, application ID `rw.rcasda.app.adtest` and launcher name **SabbathLight Ad Test**. Run it with `sh tool/build_ad_preview.sh` from `mobile`. It installs beside the reading app, has no book/history/notebook integration and never changes the live remote advertising configuration. The Gradle guard rejects building this entry point under the normal application ID. The normal reading app does not import it and retains all existing production/placement/consent gates.

Open the separate app and tap **Load sample ad** while online. Initialization and requests happen only after that tap and use Google's Android sample banner identifier, G rating and non-personalized request. A successful network response displays the SDK's actual banner with its test-ad label; failures and timeouts show a retry message. Backgrounding removes the banner and cancels stale initialization/load callbacks. This sample-creative diagnostic does not test publisher registration, real monetization, production UMP setup or book-page eligibility. Follow [Google's sample-ad guide](https://developers.google.com/admob/flutter/test-ads). Device receipt still needs confirmation on a connected phone.

The 238-test app suite passed with both advertising test flags enabled. Four new preview checks cover no automatic initialization, the official sample/non-personalized request and retry UI, timeout/late-load rejection, and cancellation on backgrounding. No phone is attached; an actual sample-ad response still needs device confirmation.

Rewarded AI summaries remain unimplemented. The owner asked whether they were advisable; the recommendation is to keep current summaries accessible and defer a voluntary extra-summary reward until supported-language placement review, promised-reward delivery on AI failures, consent and publisher configuration are ready. The current Google language list excludes Kinyarwanda and Kiswahili, so those AI flows must not acquire Google ad code. See [reward requirements](https://support.google.com/admob/answer/7313578?hl=en) and the supported-language link above.

## Publisher configuration still required

1. Establish edition-specific rights, translation rights and ad suitability. Assess [replicated content and publisher policies](https://support.google.com/publisherpolicies/answer/10502938) separately from copyright/public-domain status. Add meaningful original value; copied public-domain text alone does not prove ad eligibility.
2. Use the AdMob account's blocking controls to review sensitive/general categories and ad content appropriate to the audience. Keep those settings in the publisher account; the SDK's G rating is not a substitute for category review.
3. Choose a developer website and publish its exact AdMob-provided `app-ads.txt` line at the website root. Typical format is `google.com, pub-<verified-publisher-id>, DIRECT, f08c47fec0942fa0`. This is documentation only: no placeholder or invented publisher ID was published. Confirm discovery and authorization in AdMob before live ads. See [app-ads.txt setup](https://developers.google.com/admob/android/app-ads).
4. Complete app registration/store linking, policy review, content review, public privacy policy, Data safety, audience and consent configuration. Replace test IDs only in a separately reviewed change after explicit approval; do not enable production from this remote switch.
5. Test eligible English/French pages, every denied state, route/tab/language changes, expired/offline config, consent changes and late callbacks on real Android/iOS. Verify no requests on unsupported screens with network inspection and test ads. Follow [Google's test-ad instructions](https://developers.google.com/admob/flutter/test-ads).

Google Play submission also needs release signing, a new version code, current target API and native-library compatibility validation, store disclosures and device testing. No listing, approval, SDK compliance certification or production ad readiness is claimed.
