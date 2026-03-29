# iOS Archive & TestFlight Upload

## Prerequisites

The project needs two plist files in the repo root that configure how `xcodebuild` exports the archive:

### ExportOptions.plist (upload to App Store Connect)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>teamID</key>
    <string>LN9WC37Y69</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>uploadSymbols</key>
    <true/>
    <key>destination</key>
    <string>upload</string>
</dict>
</plist>
```

The `destination: upload` key is what makes it upload directly to App Store Connect rather than just exporting an IPA locally.

### ExportOptionsLocal.plist (local export only)

Same as above but without the `destination` key. Produces a local IPA at the export path without uploading.

### How these work

- `method: app-store-connect` — tells xcodebuild this is an App Store / TestFlight distribution
- `signingStyle: automatic` — lets Xcode manage certificates and provisioning profiles. During export, xcodebuild re-signs the archive with the Apple Distribution certificate (even though the archive was signed with Apple Development during the archive step)
- `uploadSymbols: true` — uploads dSYM files for crash reporting
- `teamID` — your Apple Developer team ID

The Mac running the build must be signed into an Apple Developer account in Xcode that has access to the team. Xcode manages the certificates and provisioning profiles automatically.

## Build Numbers

The build number lives in `Bazzz/Bazzz.xcodeproj/project.pbxproj` as `CURRENT_PROJECT_VERSION`. Each upload to App Store Connect must have a unique build number. Bump it before archiving if the current number has already been uploaded.

## Commands

### Step 1: Archive

```bash
xcodebuild \
  -project Bazzz/Bazzz.xcodeproj \
  -scheme Bazzz \
  -configuration Release \
  -archivePath build/Bazzz.xcarchive \
  archive
```

This compiles the app in Release configuration and produces an `.xcarchive` bundle at `build/Bazzz.xcarchive`. The archive is signed with Apple Development (for local use), but the export step re-signs it for distribution.

Takes ~30-60 seconds.

### Step 2: Export and Upload

```bash
xcodebuild \
  -exportArchive \
  -archivePath build/Bazzz.xcarchive \
  -exportPath build/app-store-export \
  -exportOptionsPlist ExportOptions.plist
```

This does several things in sequence:
1. Re-signs the app with the Apple Distribution certificate
2. Re-provisions with the iOS Team Store Provisioning Profile
3. Sets CloudKit container environment to Production
4. Generates the IPA
5. Uploads the IPA to App Store Connect (because `destination: upload`)

Takes ~30-60 seconds. Look for `** EXPORT SUCCEEDED **` at the end.

### Local Export (no upload)

```bash
xcodebuild \
  -exportArchive \
  -archivePath build/Bazzz.xcarchive \
  -exportPath build/local-export \
  -exportOptionsPlist ExportOptionsLocal.plist
```

Produces `build/local-export/Bazzz.ipa` without uploading. Useful for inspecting the IPA before sending it to TestFlight.

## After Upload

- The build appears in App Store Connect within a few minutes
- Apple runs automated processing (compliance checks, etc.) which takes 5-15 minutes
- Once processing completes, the build is available in TestFlight
- If the app is already set up for external testing, new builds auto-distribute to existing testers

## Troubleshooting

### "This bundle is invalid" or build number conflicts
Bump `CURRENT_PROJECT_VERSION` in project.pbxproj. Each upload needs a unique build number.

### Signing errors during export
Make sure you're signed into the correct Apple Developer account in Xcode. The automatic signing style requires Xcode to have access to the team's certificates and profiles. Run `xcodebuild -showBuildSettings -scheme Bazzz` to check what signing identity is being used.

### Archive succeeds but export fails
Check the distribution logs at the path shown in the export output (something like `/var/folders/.../Bazzz_<date>.xcdistributionlogs`). Common issues: expired provisioning profile, missing entitlements, or App Store Connect API issues.
