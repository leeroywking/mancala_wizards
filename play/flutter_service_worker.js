'use strict';
const MANIFEST = 'flutter-app-manifest';
const TEMP = 'flutter-temp-cache';
const CACHE_NAME = 'flutter-app-cache';

const RESOURCES = {"main.dart.js": "334d54ea2ba873b8822f9b175ccaa860",
"assets/AssetManifest.json": "7da564238b50f1adff498c88cf1b23df",
"assets/assets/art/intro_seat.jpg": "91a557054ede80386b4d8312be11af25",
"assets/assets/art/intro_home.jpg": "6e8f71d5b64faebbc2e74ed767cc8db3",
"assets/assets/art/boon_perch.png": "7b7d4361cea332ef289ef7321f5b1b6e",
"assets/assets/art/stone_green.png": "4e846ab5a64c2e9dddbeea95d8433f34",
"assets/assets/art/intro_stone.jpg": "525523485b7e13b5915d284dc8d4cb3f",
"assets/assets/art/store.png": "bdb7df34ee7cff4f5229ac2d9b3e8f1a",
"assets/assets/art/wiz_bram.png": "993fb160d9b4d36e137a0486715ca16d",
"assets/assets/art/fam_salamander.png": "9c7def36018999f2e3a64b646e163bf0",
"assets/assets/art/spell_mend.png": "485a959595c5eae4a48c2d1a6999d81a",
"assets/assets/art/stone_amber.png": "a8d8fae57fa514d7f38c18e717354e51",
"assets/assets/art/wiz_thistle.png": "980ce0bcc8a49e606da9309d6de72901",
"assets/assets/art/boon_vigor.png": "a562f57e66a381212d1f5a448ce8b453",
"assets/assets/art/wiz_sigrun.png": "c6dce8bd1d7128ba117ccd370280af84",
"assets/assets/art/wiz_player.png": "851add79dd718468d66dac21d39e522e",
"assets/assets/art/fam_bat.png": "406b0b5fc6b1c647a4210d321832d25a",
"assets/assets/art/fam_owl.png": "800ffa0dc2249bcd10d470fa4761e90f",
"assets/assets/art/biome_wood.jpg": "eefaccda6c131bcbc05183b626bef935",
"assets/assets/art/intro_archmage.jpg": "1087ba5be4d03417d7b1e747621c8975",
"assets/assets/art/fam_raven.png": "3a550c2acbe467d9570bb67722f93998",
"assets/assets/art/wiz_garrick.png": "bf4ca1c4be207b514f11793f5f698764",
"assets/assets/art/spell_gust.png": "9b6f343d7d45031c0fc5e66e36a64949",
"assets/assets/art/rune_ward.png": "c9da58eb4e29f7559de68a0bb8caef85",
"assets/assets/art/boon_feather.png": "4c7e4d210e5b7711ae7a8c73c05d8e14",
"assets/assets/art/paper.jpg": "86c6577d2861c1e6d1de6501ccf15fc3",
"assets/assets/art/spell_mirror.png": "5b432f1c231b96f9d4cc669154d6141b",
"assets/assets/art/fam_magpie.png": "9f1e25b83ec7fdd44c99481e786727f1",
"assets/assets/art/title.jpg": "cff8f9041672a844aeda9efe46fa3a46",
"assets/assets/art/stone_star.png": "9dc707fe6cba49c5278cdaa7375aa033",
"assets/assets/art/intro_plain.jpg": "524e83f5a5c547d0d27d0da8b32fc3d9",
"assets/assets/art/fam_snail.png": "7672828d764e2dbf2d0bff367f498437",
"assets/assets/art/biome_mire.jpg": "0b60a131914381317c6eae737b642da7",
"assets/assets/art/wood.jpg": "25554fad194be5c30baf65c1db2bdb78",
"assets/assets/art/stone_gold.png": "06f57c6503c04847bea4c0d8a841e55c",
"assets/assets/art/wiz_grimsby.png": "6281d49e2d41b17d1db6b680fc7db490",
"assets/assets/art/fam_cat.png": "ff5fe3c547096c84e22df789637949ce",
"assets/assets/art/wiz_odalys.png": "f2998d8aefc0ad0b9ff653dce6f07e20",
"assets/assets/art/wiz_fern.png": "d3a7613220546a31490a5bb254b66125",
"assets/assets/art/biome_peak.jpg": "b1dbbf9f7c109f9ffb358885aeea68b3",
"assets/assets/art/wiz_pip.png": "8fbbc0fc3fb4295d8e6b9c3e764f6a19",
"assets/assets/art/wiz_tutor.png": "aef5136a7cf7ade385eb7c55b7b09c37",
"assets/assets/art/spell_kindle.png": "08708df8951a46f02fadd29c4b5dfc01",
"assets/assets/art/wiz_nyx.png": "f5fd0be275145f2d0ea3df23ea928a4c",
"assets/assets/art/rune_power.png": "977dd4a3f2cf4280ca9bf6b0255a45cc",
"assets/assets/art/boon_focus.png": "684defca9a112b6fbe99c0bfcddbfafe",
"assets/assets/art/wiz_sedge.png": "9273388a634971bf727a8c5a444bc682",
"assets/assets/art/stone_blue.png": "bfbb4a6d1e42c5d76b4ab035b7e12538",
"assets/assets/art/stone_ember.png": "cd180bd4b8e45200ad6f8125be17c2ea",
"assets/assets/art/fam_fox.png": "7a33e44aa4f243fcc285ede7423c82f5",
"assets/assets/art/stone_plum.png": "d148dfa452dec297dcce10a173bfeb8f",
"assets/assets/art/fam_drake.png": "24a4b686370f4e90c3ab270709c8d379",
"assets/assets/art/intro_long.jpg": "d7b4ad1a788f36b0c5d4711f15dec042",
"assets/assets/art/intro_wizard.jpg": "37359b67ef999a1f95c98260909945c5",
"assets/assets/art/fam_toad.png": "a67c3aca9acdd2f0564a300a3bec666d",
"assets/assets/art/wiz_morwen.png": "061ed5b0874258db67c849766b9ee7e4",
"assets/assets/art/fam_scarab.png": "3157d1aa3e3abe9f57e3ee6833e5aaa4",
"assets/assets/art/wiz_vesper.png": "cbb7a08204452190757831899d7838f8",
"assets/assets/art/fam_hare.png": "955595503c11b0735922de31fdb23eec",
"assets/assets/art/coin.png": "271a8bc25a84eeeefe597bb6b39b8fca",
"assets/assets/art/rune_plenty.png": "5ded27c3bd8d2d9e90fcf4482db3e9f2",
"assets/assets/art/wiz_quillon.png": "4a23cc27eb27158c058ac3eedd6d9cc5",
"assets/assets/art/fam_rat.png": "4b90070c1f78324235a55377b0ec46a0",
"assets/assets/art/fam_moth.png": "d96b759455f7ee07a614e7f4b7988175",
"assets/assets/art/wiz_brindle.png": "68671ed3b243ef6f246a7b2878bbd2a8",
"assets/assets/art/pit.png": "62e54b56472439edf07b978528ce08cd",
"assets/assets/art/stone_rose.png": "f91c5415d9cee656cf6214929d3524b4",
"assets/assets/art/fam_hedgehog.png": "b28c0f2799c382a389541560227e7b83",
"assets/assets/fonts/AtkinsonHyperlegible-Regular.ttf": "43b63ccfb94f25a68c23a34e556753d1",
"assets/assets/fonts/IMFeENit28P.ttf": "b2d2a2d80dc43d2f9982aa8af071202d",
"assets/assets/fonts/PatrickHand-Regular.ttf": "5771ceaf12961b3c26914a70e18dcca8",
"assets/assets/fonts/IMFeENrm28P.ttf": "eafe961d2a9915cc70f5bda3ed4f9803",
"assets/assets/fonts/AtkinsonHyperlegible-Italic.ttf": "ff0476db45c83a793abff768c58a7928",
"assets/assets/audio/note8.wav": "136cf76e2dcad98e81a535f56a6f4d9b",
"assets/assets/audio/hit.wav": "2dd6d614f75ed13da6aafea32865ee60",
"assets/assets/audio/extra.wav": "0f46b842d1b690b64946a34daa455eca",
"assets/assets/audio/note7.wav": "65586e5d75a26e58643573c000167731",
"assets/assets/audio/note2.wav": "9553acb686676650b5c7404631bc8be8",
"assets/assets/audio/tap.wav": "1a076e06c6912438c7f9050b4b4e0e44",
"assets/assets/audio/pickup.wav": "506f385080ac69526068027275f5c222",
"assets/assets/audio/note0.wav": "55695ecb76ebc2b260287beeb750f2dc",
"assets/assets/audio/note9.wav": "ed98cc63eb285bc9301190f05252bee3",
"assets/assets/audio/note1.wav": "1733e46d1845c68d182646f334a365f7",
"assets/assets/audio/spell.wav": "77d98255905e03627febfd745b04c463",
"assets/assets/audio/capture.wav": "b911cb1e1870cb64245c63fa49c0146f",
"assets/assets/audio/tally.wav": "d4b2ba1e9a923182d55132efe2a4c292",
"assets/assets/audio/refill.wav": "1a46de26e43b99a07778dbd8b6974e8a",
"assets/assets/audio/boon.wav": "5140c4b1e1e2199dff3e7534aa57ba65",
"assets/assets/audio/win.wav": "fe3f7760dbcaee21986dc43b16f34654",
"assets/assets/audio/lose.wav": "3a86114fde75ceb8419dbfed09619374",
"assets/assets/audio/note5.wav": "f99e19fb86d8854118ffe6c919ce1c5c",
"assets/assets/audio/note4.wav": "9ebd40ffb5dc605e0ed31a2a293be72f",
"assets/assets/audio/note6.wav": "bfadd80fb75a22ebc4dfbc290ac04929",
"assets/assets/audio/store.wav": "35d7ac1b2f4d5e164f0b8b9250552e0d",
"assets/assets/audio/cast.wav": "6a8d02deb2b1a7b83ee99d1274d4336e",
"assets/assets/audio/sweep.wav": "fe034d2310efab7f8147e967576e2ea3",
"assets/assets/audio/coin.wav": "8bdc799d58554cf5e3c6056f423220b0",
"assets/assets/audio/thunder.wav": "c093fc981582b4eeb4f63cce37944120",
"assets/assets/audio/note3.wav": "969a9bc4907f23a7cade486b17db8a0e",
"assets/shaders/ink_sparkle.frag": "ecc85a2e95f5e9f53123dcaf8cb9b6ce",
"assets/fonts/MaterialIcons-Regular.otf": "0db35ae7a415370b89e807027510caf0",
"assets/NOTICES": "bfdec097ee71baca00b387ca2a10271e",
"assets/AssetManifest.bin": "fcc20052c2cc1d28a65717ff81822b14",
"assets/packages/cupertino_icons/assets/CupertinoIcons.ttf": "e986ebe42ef785b27164c36a9abc7818",
"assets/AssetManifest.bin.json": "31eac1afb1ccc56b8fe611031eac7eaf",
"assets/FontManifest.json": "1b67c661109406cac1202157ed4a729b",
"version.json": "d14f460e3ca8b4fb15690fcd85566353",
"index.html": "65b2e2f7636d4fdc7ce410119db4575e",
"/": "65b2e2f7636d4fdc7ce410119db4575e",
"flutter_bootstrap.js": "aeee27bcccb6ec8a418badba46c62753",
"favicon.png": "14e792d6d52c0363fc0aacd300b64182",
"flutter.js": "4b2350e14c6650ba82871f60906437ea",
"manifest.json": "528bc32a5d9a2d1dbdeb4754826455cc",
"canvaskit/skwasm.wasm": "828c26a0b1cc8eb1adacbdd0c5e8bcfa",
"canvaskit/canvaskit.wasm": "e7602c687313cfac5f495c5eac2fb324",
"canvaskit/canvaskit.js": "26eef3024dbc64886b7f48e1b6fb05cf",
"canvaskit/skwasm.js.symbols": "96263e00e3c9bd9cd878ead867c04f3c",
"canvaskit/skwasm.worker.js": "89990e8c92bcb123999aa81f7e203b1c",
"canvaskit/skwasm.js": "ac0f73826b925320a1e9b0d3fd7da61c",
"canvaskit/canvaskit.js.symbols": "efc2cd87d1ff6c586b7d4c7083063a40",
"canvaskit/chromium/canvaskit.wasm": "ea5ab288728f7200f398f60089048b48",
"canvaskit/chromium/canvaskit.js": "b7ba6d908089f706772b2007c37e6da4",
"canvaskit/chromium/canvaskit.js.symbols": "e115ddcfad5f5b98a90e389433606502",
"icons/Icon-maskable-192.png": "03dbfad302feeec08768cdac164787a6",
"icons/Icon-maskable-512.png": "7ca17c01276ca8af98df76a471d62a4b",
"icons/Icon-512.png": "7ca17c01276ca8af98df76a471d62a4b",
"icons/Icon-192.png": "03dbfad302feeec08768cdac164787a6"};
// The application shell files that are downloaded before a service worker can
// start.
const CORE = ["main.dart.js",
"index.html",
"flutter_bootstrap.js",
"assets/AssetManifest.bin.json",
"assets/FontManifest.json"];

// During install, the TEMP cache is populated with the application shell files.
self.addEventListener("install", (event) => {
  self.skipWaiting();
  return event.waitUntil(
    caches.open(TEMP).then((cache) => {
      return cache.addAll(
        CORE.map((value) => new Request(value, {'cache': 'reload'})));
    })
  );
});
// During activate, the cache is populated with the temp files downloaded in
// install. If this service worker is upgrading from one with a saved
// MANIFEST, then use this to retain unchanged resource files.
self.addEventListener("activate", function(event) {
  return event.waitUntil(async function() {
    try {
      var contentCache = await caches.open(CACHE_NAME);
      var tempCache = await caches.open(TEMP);
      var manifestCache = await caches.open(MANIFEST);
      var manifest = await manifestCache.match('manifest');
      // When there is no prior manifest, clear the entire cache.
      if (!manifest) {
        await caches.delete(CACHE_NAME);
        contentCache = await caches.open(CACHE_NAME);
        for (var request of await tempCache.keys()) {
          var response = await tempCache.match(request);
          await contentCache.put(request, response);
        }
        await caches.delete(TEMP);
        // Save the manifest to make future upgrades efficient.
        await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
        // Claim client to enable caching on first launch
        self.clients.claim();
        return;
      }
      var oldManifest = await manifest.json();
      var origin = self.location.origin;
      for (var request of await contentCache.keys()) {
        var key = request.url.substring(origin.length + 1);
        if (key == "") {
          key = "/";
        }
        // If a resource from the old manifest is not in the new cache, or if
        // the MD5 sum has changed, delete it. Otherwise the resource is left
        // in the cache and can be reused by the new service worker.
        if (!RESOURCES[key] || RESOURCES[key] != oldManifest[key]) {
          await contentCache.delete(request);
        }
      }
      // Populate the cache with the app shell TEMP files, potentially overwriting
      // cache files preserved above.
      for (var request of await tempCache.keys()) {
        var response = await tempCache.match(request);
        await contentCache.put(request, response);
      }
      await caches.delete(TEMP);
      // Save the manifest to make future upgrades efficient.
      await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
      // Claim client to enable caching on first launch
      self.clients.claim();
      return;
    } catch (err) {
      // On an unhandled exception the state of the cache cannot be guaranteed.
      console.error('Failed to upgrade service worker: ' + err);
      await caches.delete(CACHE_NAME);
      await caches.delete(TEMP);
      await caches.delete(MANIFEST);
    }
  }());
});
// The fetch handler redirects requests for RESOURCE files to the service
// worker cache.
self.addEventListener("fetch", (event) => {
  if (event.request.method !== 'GET') {
    return;
  }
  var origin = self.location.origin;
  var key = event.request.url.substring(origin.length + 1);
  // Redirect URLs to the index.html
  if (key.indexOf('?v=') != -1) {
    key = key.split('?v=')[0];
  }
  if (event.request.url == origin || event.request.url.startsWith(origin + '/#') || key == '') {
    key = '/';
  }
  // If the URL is not the RESOURCE list then return to signal that the
  // browser should take over.
  if (!RESOURCES[key]) {
    return;
  }
  // If the URL is the index.html, perform an online-first request.
  if (key == '/') {
    return onlineFirst(event);
  }
  event.respondWith(caches.open(CACHE_NAME)
    .then((cache) =>  {
      return cache.match(event.request).then((response) => {
        // Either respond with the cached resource, or perform a fetch and
        // lazily populate the cache only if the resource was successfully fetched.
        return response || fetch(event.request).then((response) => {
          if (response && Boolean(response.ok)) {
            cache.put(event.request, response.clone());
          }
          return response;
        });
      })
    })
  );
});
self.addEventListener('message', (event) => {
  // SkipWaiting can be used to immediately activate a waiting service worker.
  // This will also require a page refresh triggered by the main worker.
  if (event.data === 'skipWaiting') {
    self.skipWaiting();
    return;
  }
  if (event.data === 'downloadOffline') {
    downloadOffline();
    return;
  }
});
// Download offline will check the RESOURCES for all files not in the cache
// and populate them.
async function downloadOffline() {
  var resources = [];
  var contentCache = await caches.open(CACHE_NAME);
  var currentContent = {};
  for (var request of await contentCache.keys()) {
    var key = request.url.substring(origin.length + 1);
    if (key == "") {
      key = "/";
    }
    currentContent[key] = true;
  }
  for (var resourceKey of Object.keys(RESOURCES)) {
    if (!currentContent[resourceKey]) {
      resources.push(resourceKey);
    }
  }
  return contentCache.addAll(resources);
}
// Attempt to download the resource online before falling back to
// the offline cache.
function onlineFirst(event) {
  return event.respondWith(
    fetch(event.request).then((response) => {
      return caches.open(CACHE_NAME).then((cache) => {
        cache.put(event.request, response.clone());
        return response;
      });
    }).catch((error) => {
      return caches.open(CACHE_NAME).then((cache) => {
        return cache.match(event.request).then((response) => {
          if (response != null) {
            return response;
          }
          throw error;
        });
      });
    })
  );
}
