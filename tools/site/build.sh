#!/usr/bin/env bash
# Puts the website together in build/site: the pages from site/, the
# browser build of the game under play/, and the press kit zip.
#
#   tools/site/build.sh            # for https://<user>.github.io/mancala_wizards/
#   BASE=/ tools/site/build.sh     # for a domain of its own
#
# To publish, push the contents of build/site to the gh-pages branch.
set -euo pipefail
cd "$(dirname "$0")/../.."
BASE="${BASE:-/mancala_wizards/}"

# --no-web-resources-cdn keeps the rendering engine on this site instead of
# fetching it from a Google server.
flutter build web --release --no-web-resources-cdn --base-href "${BASE}play/"

rm -rf build/site
mkdir -p build/site
cp -r site/. build/site/
cp -r build/web build/site/play
touch build/site/.nojekyll

rm -f build/site/press/mancala-wizards-press-kit.zip
(cd build/site/press && zip -q -r -X mancala-wizards-press-kit.zip \
    factsheet.txt icon-512.png feature-1024x500.png screenshots art)

echo "Site is in build/site"
