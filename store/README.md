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
- **Privacy policy**: `PRIVACY.md`, published at
  https://leeroywking.github.io/mancala_wizards/privacy.html
- **Adaptive launcher icon**, game category in the manifest, and drawing
  into the camera-cutout area.
- **16 KB memory pages.** Play requires this for apps targeting Android 15
  and later. The native libraries are built 16 KB aligned and the Android
  Gradle Plugin is 8.7, which packs them correctly.
- **Checked on an Android 16 emulator**: launches, fills the screen in
  landscape, the back button closes the Story page and leaves from the
  title, and the launcher icon is not clipped.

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
## Decisions that are yours

1. **Package name.** `com.mancalawizards.game` can never be changed after
   the first upload. Say so now if you want a different one.
2. **Target audience.** If you include any age group under 13, the app
   falls under Play's Families policy. It should meet that policy as it
   stands (no ads, no data, no links out), but the rules are stricter for
   every later update. Declaring 13 and over may not avoid it: with a
   child hero and storybook art, Play may still judge the app to appeal to
   children and ask you to comply. Read the Families policy before
   choosing.
3. **Contact email** shown publicly on the listing.
4. **Countries** to distribute in.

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

## Preview video

A 53 second gameplay trailer, filmed from the game itself by
`tools/trailer/`, is attached to the GitHub release as
`mancala-wizards-trailer.mp4`. Its music is made for the trailer; the game
has none. Play does not take a video file: upload it to
YouTube and paste the link into Main store listing > Graphics > Preview
video. Google's help says the video must be embeddable and not a Short or
a live video. Third-party guides add: public or unlisted, not
age-restricted, ads turned off, and that the store autoplays only about
the first 30 seconds. Confirm those in the console.

## Not done yet

- It has been played on a real phone through most versions, but the
  release checks (install, old saves, new features) run on emulators.
  Play the build you upload on a real phone once before the closed test.
- No tablet or Chromebook screenshots. They are optional.
- No pre-launch report yet; Play produces one on the first upload.

## Website and press kit

The site at https://leeroywking.github.io/mancala_wizards/ has a landing
page, a press kit (`press.html`, with a zip of the graphics), the privacy
policy (`privacy.html`) and the browser build of the game under `play/`.
Its pages are in `site/`. `tools/site/build.sh` puts the site together in
`build/site`; publishing is a push of that folder to the `gh-pages`
branch. `tools/site/media.py` remakes the pictures from the game's art.
The pages use relative links, so a move to a domain of its own only needs
`BASE=/ tools/site/build.sh`.
