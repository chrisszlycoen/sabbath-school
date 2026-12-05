# SabbathLight Google Play testing

This prepares a Google Play **testing** release. It is not a claim that Google has
received, verified or approved the app. Keep the current Google sample banners;
do not enable live advertising during this step.

## App and account

- The app owner now plans to use another person's developer account. That account's
  type, verification status and production access have not been confirmed. Its
  owner can upload this bundle or invite the app owner through Users and permissions.
- App name: SabbathLight.
- Package: `rw.rcasda.app` (keep the existing identifier).
- Suggested category: Books & Reference; app, not game.
- Existing public support email: `uhiriwechrisostom0@gmail.com`, from Help & support.
- Privacy policy: `https://chrisszlycoen.github.io/sabbath-school/privacy/`.
- Default listing draft: `mobile/store/en-US/`; listing language is a Console choice.
- Owner still needs to complete any account/identity/device verification shown by Google.

## Testing bundle

Run `mobile/tool/build_play_test.sh` from a checkout with the private signing
configuration already installed. Do not put the signing configuration in Git.
The script creates version 1.6.2, code 6015, using the existing release certificate
and the hosted reading API. The code exceeds all released split APK codes: 3014,
4014 and 6014. Increase it for every subsequent Play upload.

Automatic Google sample banners stay enabled in eligible English/French text
readers. Kinyarwanda, Kiswahili, mixed, private, empty and scanned-image placements
remain excluded. The bundle must not contain live publisher advertising IDs.

The current signing certificate SHA-256 is
`c9d2bb370cc436b1a674706458169e9e8b22fa0d72ce17a50e70522ddf03dbc4`.
When first enrolling in Play App Signing, use the existing app-signing identity if
Play installs must update existing sideloaded installs without uninstalling them.
Let the owner complete Google's signing enrollment and terms in Play Console;
use Google's encrypted-key export flow if requested. Never upload an unencrypted
private key, a keystore password or signing files to GitHub release assets.

## First Console steps

1. Open `https://play.google.com/console/` and select the authorized publishing
   account. Its owner can upload the bundle, or grant an invitation with the app
   and release permissions needed for this work. Do not share account passwords.
2. Select an existing SabbathLight entry if it exists. Otherwise create the app
   with the name and package above, select its listing language and pricing, and
   let the owner accept Google's declarations and signing terms.
3. Start with **Test and release → Testing → Internal testing**. Upload the signed
   `.aab`, check the package/code and complete any errors Google reports.
4. Add the owner's tester account and obtain the test opt-in link. Do not send
   tester invitations or add other people's addresses without their authorization.
5. Install from that link and check launching, four-language navigation, books,
   original-page zoom/swiping, chapter jumps, hymn audio, reminders, local notes,
   the public privacy link and automatic sample banners on eligible text pages.
6. Complete the store listing and App content forms before closed testing or a
   production-access application. Use genuine screenshots from the current app.

Internal testing alone may not receive standard policy/security review. For
personal accounts created after 13 November 2023, Google's published requirement
is a closed test with at least 12 testers opted in continuously for at least 14
days before applying for production access. Console status determines which
requirements apply to this existing account. Keep a real record of tester
feedback; do not invent participation or answers to Google's review questions.

## App content preparation

- **Ads:** the current test build contains sample advertisements; do not claim it
  contains no ads merely because they earn no revenue.
- **App access:** the reading app has no login or paywall. Optional services need
  internet access. Unpublished lessons or pending book editions are not promised
  as available content.
- **Privacy:** the public page is linked inside Privacy and names SabbathLight
  and the existing support email. It describes local study items, online requests,
  sample-ad data handling, optional pictures/sharing, reminders and deletion.
- **Target audience and IARC rating:** the owner must choose the intended age
  groups and answer the actual content questionnaire. Do not assume “Everyone”,
  exclude children without a product decision, or claim a rating Google has not
  assigned. If children are included, review Google's Families requirements.
- **Data safety:** use `google-play-data-safety-draft.md` as evidence and preparation,
  not a submitted or legally attested declaration.
- **Generated study aids:** disclose the actual limited lesson-summary/translation
  features if the Console asks. They use published lesson text, not free-form chat
  or image generation. Review the applicable policy rather than assuming an
  automatic exemption or selecting an inaccurate declaration.
- **Rights:** retain the existing permission/source records for distributed
  publications and bundled assets. Three newly located editions remain pending
  and unavailable. Do not advertise every requested translation as present.

Public launch is a later step. Google's ad-testing instructions say to replace
sample IDs before publishing publicly. This preparation does not switch on live
ads or guarantee Play approval.

## Official references (checked 5 December 2026)

- [Create and set up an app](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en)
- [Testing tracks](https://support.google.com/googleplay/android-developer/answer/9845334?hl=en)
- [New personal-account testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- [Prepare for review and privacy policy](https://support.google.com/googleplay/android-developer/answer/9859455?hl=en)
- [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en)
- [Google sample ads](https://developers.google.com/admob/flutter/test-ads)
- [Google Mobile Ads data disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure)
- [Generated-content policy scope](https://support.google.com/googleplay/android-developer/answer/14094294?hl=en)
