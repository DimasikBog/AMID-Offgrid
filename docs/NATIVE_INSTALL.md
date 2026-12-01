# Native installation and store distribution

AMID Offgrid is being prepared for native installation. The web/PWA shortcut is an optional access method, not the primary distribution method.

## Native package targets

| Platform | Package target | Status |
|---|---|---|
| Android | Release APK for direct installation; AAB for Google Play submission | CI build configured; not store-published |
| iOS | Signed IPA / App Store Connect build | Requires Apple signing and developer account; CI currently produces unsigned build output only |
| Windows | Flutter release bundle; later installer (MSIX) | CI artifact, not installer yet |
| macOS | `.app` bundle in ZIP | CI artifact; signing/notarization still required for public distribution |
| Linux | release bundle archive | CI artifact; packaging into AppImage/deb remains future work |
| Web | website/PWA | Secondary option |

## Build artifacts

The workflow **Native install builds** runs manually or on `main` pushes and published releases. It attempts Android APK, Windows, Linux and Apple builds and uploads them as workflow artifacts. Build success is only established by the workflow run, not by this document.

## Google Play

1. Configure Android release signing in protected GitHub Actions secrets (keystore, store password, key password and alias).
2. Produce an Android App Bundle (`flutter build appbundle --release`).
3. Configure Play Console app listing, privacy policy, data safety, testing tracks and signing.
4. Upload the AAB and use internal testing before public rollout.

## Apple App Store

A signed IPA cannot be produced without Apple's signing identity/provisioning setup. Configure signing credentials securely in CI, then archive and upload through App Store Connect. An iPhone app cannot be installed like a Play Store app from a normal website without an Apple-approved distribution method.

## Windows

The current CI output is the Flutter release folder. Next packaging milestone is a signed MSIX installer with app identity and update support. Avoid unsigned installer distribution as a final consumer experience.

## Release process

Publish a GitHub Release with versioned assets and checksums. The Download Center should link to platform-specific installers only when the release actually contains those assets. Do not label CI artifacts as store-ready installers.
