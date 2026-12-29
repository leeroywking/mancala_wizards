# Getting Mancala Wizards onto iPhones for playtesting

Nothing here has been built or run on Apple hardware yet. The `ios/`
folder was generated and configured on Linux, which cannot compile it.

## Today: the browser build

`flutter build web --release --base-href /mancala_wizards/` makes a copy
that runs in Safari. Testers open a link and turn the phone sideways; they
can use Share > Add to Home Screen to get an icon and a full screen.

Limits in the browser: no vibration, sound starts after the first tap,
progress is kept in Safari's site data (cleared if the tester clears it),
and speed on a real iPhone is untested.

## The real thing: TestFlight

TestFlight is the only practical way to put a native build on testers'
phones.

1. Join the Apple Developer Program (99 USD a year).
2. In App Store Connect create the app with bundle id
   `com.mancalawizards.game`.
3. Create an App Store Connect API key (Users and Access > Integrations),
   role App Manager.
4. Add four repository secrets on GitHub: `ASC_KEY_ID`, `ASC_ISSUER_ID`,
   `ASC_KEY_P8` (the key file's contents) and `APPLE_TEAM_ID`.
5. Run the "iOS build" workflow from the Actions tab. It builds on a macOS
   runner, signs, and uploads to TestFlight. Standard runners are free for
   public repositories. Without the secrets the same workflow produces an
   unsigned `.ipa`, which only shows that the app compiles.
6. In TestFlight add testers. Internal testers (people on your team) get
   builds at once; external testers, by email or public link, need a
   one-time beta review of the first build.

With a Mac instead: open `ios/Runner.xcworkspace` in Xcode, pick your
team under Signing, then Product > Archive > Distribute.

Never commit the API key or any certificate.

## Already set in the project

Landscape only, full screen, the app icon, display name, board-games
category, and the no-encryption export answer TestFlight asks for.
