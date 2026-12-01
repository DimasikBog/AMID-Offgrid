# AMID Offgrid platform matrix

| Platform | Target packaging | Automated build goal | Physical verification |
|---|---|---|---|
| iOS / iPhone | Signed IPA / TestFlight / App Store | macOS runner, unsigned build first | Priority: user's iPhone |
| Windows x64 | Installer / MSIX | Windows runner | Priority: ASUS TUF F15 |
| Android | APK / AAB | Android build | External testers |
| macOS | App bundle / DMG | macOS runner | External testers |
| Linux | Linux bundle | Linux runner | External testers |
| Web | hosted build | Flutter web build | Browser matrix |
| watchOS / Apple Watch | Separate watchOS companion target | Requires separate native target/tooling/signing; not covered by Flutter desktop/mobile build alone | External tester with Apple Watch |
| Wear OS | Wearable APK / app target | Requires wearable-specific target and validation; phone APK is not a watch app | External tester with Wear OS |

## Build validation vs device acceptance
A successful compile only validates the build environment and selected code paths. It does not prove installation, sensors, battery, networking, offline persistence, store compliance or compatibility on all devices. Track those independently in beta reports.
