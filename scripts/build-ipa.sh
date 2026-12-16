#!/bin/bash
set -euo pipefail

PROJECT="ThreeOneOSSix.xcodeproj"
BUNDLE_ID="com.qingtang.3106"

xcodebuild -version

# Keep the shared scheme available for CI builds.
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

BUILD_DIR="$RUNNER_TEMP/unsigned-build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# Compile for a real iPhoneOS target with signing completely disabled.
xcodebuild build   -project "$PROJECT"   -scheme 3106   -configuration Release   -sdk iphoneos   -destination 'generic/platform=iOS'   -derivedDataPath "$RUNNER_TEMP/DerivedData"   CONFIGURATION_BUILD_DIR="$BUILD_DIR"   CODE_SIGNING_ALLOWED=NO   CODE_SIGNING_REQUIRED=NO   CODE_SIGN_IDENTITY=""   DEVELOPMENT_TEAM=""   PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"   CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER"   | tee "$RUNNER_TEMP/xcodebuild.log"

APP=$(find "$BUILD_DIR" -maxdepth 1 -type d -name '*.app' -print -quit)
test -n "$APP"

# Package the unsigned .app into a normal .ipa container.
rm -rf "$RUNNER_TEMP/Payload" "$RUNNER_TEMP/unsigned-export"
mkdir -p "$RUNNER_TEMP/Payload" "$RUNNER_TEMP/unsigned-export"
cp -R "$APP" "$RUNNER_TEMP/Payload/"

(cd "$RUNNER_TEMP/unsigned-export" && /usr/bin/zip -qry "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa" ../Payload)

cp "$RUNNER_TEMP/unsigned-export/Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa" .
shasum -a 256 "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa" > "Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa.sha256"

echo "Unsigned IPA created: Robo-iOS-build-$GITHUB_RUN_NUMBER.ipa"
