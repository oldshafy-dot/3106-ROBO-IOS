#!/bin/bash
set -euo pipefail
PROJECT="ThreeOneOSSix.xcodeproj"
BUNDLE_ID="com.qingtang.3106"
xcodebuild -version
printf '%s' "$IOS_CERTIFICATE_BASE64" | base64 --decode > "$RUNNER_TEMP/signing.p12"
security create-keychain -p runner "$RUNNER_TEMP/signing.keychain-db"
security set-keychain-settings -lut 21600 "$RUNNER_TEMP/signing.keychain-db"
security unlock-keychain -p runner "$RUNNER_TEMP/signing.keychain-db"
security import "$RUNNER_TEMP/signing.p12" -k "$RUNNER_TEMP/signing.keychain-db" -P "$IOS_CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security list-keychain -d user -s "$RUNNER_TEMP/signing.keychain-db"
security default-keychain -s "$RUNNER_TEMP/signing.keychain-db"
security find-identity -v -p codesigning "$RUNNER_TEMP/signing.keychain-db"
printf '%s' "$IOS_PROVISIONING_PROFILE_BASE64" | base64 --decode > "$RUNNER_TEMP/robo.mobileprovision"
security cms -D -i "$RUNNER_TEMP/robo.mobileprovision" > "$RUNNER_TEMP/profile.plist"
UUID=$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$RUNNER_TEMP/profile.plist")
APPID=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$RUNNER_TEMP/profile.plist")
TEAM=$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$RUNNER_TEMP/profile.plist")
test "$TEAM" = "$IOS_TEAM_ID"
test "$APPID" = "$IOS_TEAM_ID.$BUNDLE_ID"
mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
cp "$RUNNER_TEMP/robo.mobileprovision" "$HOME/Library/MobileDevice/Provisioning Profiles/$UUID.mobileprovision"
sed -i '' "s/CURRENT_PROJECT_VERSION = [^;]*;/CURRENT_PROJECT_VERSION = $GITHUB_RUN_NUMBER;/g" "$PROJECT/project.pbxproj"
mkdir -p "$PROJECT/xcshareddata/xcschemes"
cat > "$PROJECT/xcshareddata/xcschemes/3106.xcscheme" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2630" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="3105A500" BuildableName="airliftios.app" BlueprintName="3106" ReferencedContainer="container:ThreeOneOSSix.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB"/>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB"/>
<ProfileAction buildConfiguration="Release"/>
<AnalyzeAction buildConfiguration="Debug"/>
<ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
EOF
xcodebuild -list -project "$PROJECT"
xcodebuild archive -project "$PROJECT" -scheme 3106 -configuration Release -sdk iphoneos -archivePath "$RUNNER_TEMP/Robo-iOS.xcarchive" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Distribution" DEVELOPMENT_TEAM="$IOS_TEAM_ID" PROVISIONING_PROFILE_SPECIFIER="$UUID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" | tee "$RUNNER_TEMP/xcodebuild.log"
APP=$(find "$RUNNER_TEMP/Robo-iOS.xcarchive/Products/Applications" -maxdepth 1 -name '*.app' -print -quit)
test -n "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -dvvv "$APP" 2>&1 | tee "$RUNNER_TEMP/codesign.txt"
grep -Eq '^Authority=Apple (Distribution|Development)' "$RUNNER_TEMP/codesign.txt"
cat > "$RUNNER_TEMP/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>method</key><string>development</string>
<key>teamID</key><string>$IOS_TEAM_ID</string>
<key>signingStyle</key><string>manual</string>
<key>provisioningProfiles</key><dict><key>$BUNDLE_ID</key><string>$UUID</string></dict>
</dict></plist>
EOF
xcodebuild -exportArchive -archivePath "$RUNNER_TEMP/Robo-iOS.xcarchive" -exportOptionsPlist "$RUNNER_TEMP/ExportOptions.plist" -exportPath "$RUNNER_TEMP/export"
IPA=$(find "$RUNNER_TEMP/export" -maxdepth 1 -name '*.ipa' -print -quit)
test -n "$IPA"
cp "$IPA" "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa"
shasum -a 256 "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa" > "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa.sha256"
