# Getting Mancala Wizards onto Google Play

What is ready in this repository, and what has to be done by hand in the
Play Console. Requirements were checked on 27 December 2026; confirm them
in the console, because Google changes them.

## Ready

- **Target API level.** The app targets Android 16 (API 36), which Play
  requires for new apps since 31 August 2026.
- **App bundle.** Build it with the upload key:

  ```
  MW_PLAY=1 flutter build appbundle --release
  ```

  The file is `build/app/outputs/bundle/release/app-release.aab`.
  Raise `version:` in `pubspec.yaml` before every upload; Play refuses a
  version code it has seen.
- **Upload key.** `android/key.properties` (not in git) points at the
  keystore and holds its password. Back up both files somewhere safe. If
  they are lost, Google can reset the upload key, but it takes a support
  request.
- **Sideloaded APKs** from GitHub releases are still signed with the debug
  key, so they keep updating over each other. A copy installed from Play
  is signed by Google, so remove the sideloaded copy before installing
  from Play.
- **Listing text and graphics**: `listing.md`, `icon-512.png`,
  `feature-1024x500.png`, `screenshots/`.
- **Privacy policy**: `PRIVACY.md` at the top of the repository.
- **Adaptive launcher icon**, game category in the manifest, and drawing
  into the camera-cutout area.

## Answers for the console forms

- **Ads:** no.
- **In-app purchases:** none. Free app.
- **Data safety:** no data collected, no data shared. The app has no
  internet permission.
- **App access:** everything is available without an account.
- **Content rating questionnaire (IARC):** category Game. No violence
  beyond cartoon magic with no injury shown, no fear, no sexual content,
  no language, no drugs, no gambling with real or simulated money, no user
  interaction, no location sharing, no purchases. Mancala is a traditional
  board game, not a gambling game; the coin toss only decides who moves
  first.
- **Government, financial, health, news app:** no to all.
- **Art:** the paintings were generated with an Apache-2.0 image model
  (see `tools/art`). Play's AI-generated content policy covers apps that
  generate content for users, which this app does not do.

## Decisions that are yours

1. **Target audience.** If you include any age group under 13, the app
   falls under Play's Families policy. It should meet that policy as it
   stands (no ads, no data, no links out), but review takes longer and the
   rules are stricter for every later update. Choosing 13 and over avoids
   it; the game stays just as kid friendly either way.
2. **Contact email** shown publicly on the listing.
3. **Countries** to distribute in.

## Steps in the Play Console

1. Create a developer account (25 USD, one time) and finish identity
   verification.
2. Create the app: name "Mancala Wizards", type Game, free.
3. Fill in App content: privacy policy URL, ads, app access, content
   rating, target audience, data safety, using the answers above.
4. Fill in the main store listing from `listing.md` and upload the
   graphics.
5. Let Play manage app signing (the default) and upload the `.aab` to a
   closed testing track.
6. **Personal accounts created after 13 November 2023** must run a closed
   test with at least 12 testers opted in for 14 days in a row before
   applying for production. Start this early; it is the slow part.
7. Apply for production access, then promote the release.

## Not done yet

- Never run on a physical phone by the developer tooling; sound has not
  been heard on the emulator. Play both before the closed test.
- No tablet or Chromebook screenshots. They are optional.
- No pre-launch report yet; Play produces one on the first upload.
