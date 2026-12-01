# AMID Offgrid — Native installation, priority devices

**Primary verification devices:** the user's iPhone and ASUS TUF Gaming F15 laptop running Windows. Android is a secondary CI target and is not required for primary acceptance.

## Priority deliverables

| Device/platform | Intended installation experience | Current CI output / status |
|---|---|---|
| iPhone / iOS | App Store or signed IPA via an approved Apple distribution method | Unsigned iOS `.app` CI artifact; cannot install on the user's iPhone without signing/provisioning |
| ASUS TUF F15 / Windows x64 | Installer (prefer signed MSIX); install/uninstall via Windows, Start menu entry and updates | Flutter release bundle CI artifact; installer packaging and hardware acceptance remain pending |
| Android | Play Store or release APK | Secondary; not the user's test device |
| Web/PWA | Optional web access | Existing Pages deployment; not the intended native experience |

## CI

The **Priority native builds (iPhone + Windows)** workflow builds Windows x64 and an unsigned iOS release app on GitHub Actions. Artifacts are available only after a successful workflow run. These artifacts are not store packages.

## iPhone distribution

An unsigned `.app` cannot be installed on a typical iPhone. Device installation and App Store release require signing and provisioning through Apple-supported workflows. Options include an Apple Developer account and Xcode/App Store Connect, TestFlight for beta distribution, and App Store release. We will not claim the iPhone app is installed or tested until the user can install and run it on the physical phone.

## Windows installation goal

The immediate test target is the ASUS TUF Gaming F15. The next packaging milestone is a signed MSIX or conventional installer that registers the app, creates Start-menu shortcuts, supports clean uninstall and has a clear upgrade path. The current CI folder is not an installer. Windows physical testing must cover launch, offline maps, local files, audio, permissions, backup/restore and uninstall/reinstall.

## Store readiness

Store publication requires platform accounts, signing, privacy/data disclosures, screenshots, store metadata, review and platform-specific testing. The repository build workflow alone does not publish to either store.
