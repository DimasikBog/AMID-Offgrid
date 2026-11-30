# Third-party notices

The app is an independent implementation. It does not include the apps,
accounts or messaging protocols of Kiwix, Organic Maps, PocketPal, Briar or
BitChat. Do not claim affiliation or interoperability without a separate tested
integration and applicable permissions/licenses.

- Flutter and Dart: retain the license notices distributed with their SDKs.
- Bundled Roboto variable font: Google Fonts, SIL Open Font License 1.1.
  Original license and source/blob/SHA-256 are in assets/fonts/. The font is
  bundled for offline Cyrillic/Latin rendering; AMID's MIT grant does not
  relicense the font.
- Pub dependencies: versions and hosted-package digests are recorded in
  pubspec.lock. The app's «Ліцензії компонентів» screen exposes registered
  Flutter/plugin notices. Native transitive libraries also require review.
- Natural Earth world geometry in assets/world.geojson: public domain,
  https://www.naturalearthdata.com/about/terms-of-use/ .
- Bundled/downloadable Qwen3-0.6B-GGUF: Qwen Team, Apache-2.0; pinned revision and
  SHA-256 in assets/offline_model/catalog.json. Full native builds bundle the
  model; source/light builds download it explicitly. The official license is
  retained in assets/offline_model/QWEN_LICENSE.txt and exposed in app notices.
  https://huggingface.co/Qwen/Qwen3-0.6B-GGUF .
- User-imported texts, maps and models retain their original licenses. A file's
  presence or ability to import it does not grant redistribution rights.

AMID application code is available under the MIT license in LICENSE, as
authorized by the owner for this open-source release. This grant does not
relicense Flutter, Gradle, plugins, native dependencies, Natural Earth or
user-imported materials. Their original terms and notices continue to apply.
Before store publication audit the complete native dependency notices and
attribution requirements against the final built artifacts.

## Music player and user audio

Audio playback uses [audioplayers](https://pub.dev/packages/audioplayers) (MIT).
The app does not bundle commercial music. Imported audio retains its own rights.
Wikimedia Commons downloads retain source, author and license metadata (CC BY,
CC BY-SA, CC0 or public-domain declarations); these are not relicensed as MIT.
See [music guide](docs/GAMES_AND_MUSIC.md).

## Street and walking-network data

Detailed street tiles and downloaded walking graphs use OpenStreetMap data under
ODbL 1.0: https://www.openstreetmap.org/copyright . Graph packs retain attribution
and an OSM snapshot note; exports identify their source and offline calculation.
The AMID MIT license does not relicense this derived geographic database.
Street rendering uses Protomaps; walking preparation explicitly contacts the
selected public Overpass instance (FOSSGIS or Private.coffee). No router binary
from Organic Maps, Valhalla or GraphHopper is bundled.

The Kolín/Pražská JSON fixture and prepared example contain a small OSM data
extract under the same ODbL terms. Their source URL and retrieval date are
retained in the fixture. Editing metadata and unrelated relation records were
removed; pedestrian topology was retained. The editing API is not used as an
in-app read-only bulk source; production area preparation uses Overpass or files.
