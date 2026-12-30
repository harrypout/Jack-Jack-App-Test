#!/bin/bash
# Xcode Cloud runs this from ios/ci_scripts before it resolves the workspace.
set -euo pipefail
cd "${CI_PRIMARY_REPOSITORY_PATH:?Missing checkout path}"
export COCOAPODS_DISABLE_STATS=true FLUTTER_SUPPRESS_ANALYTICS=true
export LANG=en_US.UTF-8 BUNDLE_FROZEN=true
if [[ "${CI_XCODE_PROJECT:-}" == *.xcodeproj ]]; then
  echo 'error: Set the Xcode Cloud project to ios/Runner.xcworkspace so it includes Pods.' >&2
  exit 1
fi

# Prepare only the Bluetooth asset. Never forward its value to package installers.
python3 tool/prepare_cloud_ble.py
unset JACKJACK_BLE_ENV

flutter_version=$(python3 -c 'import json; print(json.load(open(".fvmrc"))["flutter"])')
if ! command -v flutter >/dev/null; then
  sdk=$(mktemp -d "${CI_WORKSPACE_PATH:-$HOME}/jackjack-flutter.XXXXXXXX")
  git clone --depth 1 --branch "$flutter_version" https://github.com/flutter/flutter.git "$sdk"
  export PATH="$sdk/bin:$PATH"
fi
flutter precache --ios
flutter --version --machine | python3 -c '
import json, sys
if json.load(sys.stdin)["frameworkVersion"] != sys.argv[1]:
    sys.exit("error: Flutter version differs from .fvmrc")
' "$flutter_version"
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs

# Use the same CocoaPods and JSON versions as local archives and GitHub Actions.
if ! ruby -e 'exit RUBY_VERSION.start_with?("3.4.")'; then
  export HOMEBREW_NO_AUTO_UPDATE=1
  if [[ ! -x "$(brew --prefix ruby@3.4)/bin/ruby" ]]; then
    brew install ruby@3.4
  fi
  export PATH="$(brew --prefix ruby@3.4)/bin:$PATH"
fi
bundler=$(awk '/^BUNDLED WITH$/ {getline; print $1}' Gemfile.lock)
if ! gem list --installed --exact bundler --version "$bundler" >/dev/null; then
  gem install --user-install --no-document bundler --version "$bundler"
  export PATH="$(ruby -e 'print Gem.user_dir')/bin:$PATH"
fi
export BUNDLE_PATH="${BUNDLE_PATH:-$PWD/vendor/bundle}"
bundle "_${bundler}_" install --jobs 4 --retry 3
(cd ios && bundle "_${bundler}_" exec pod install --deployment)

if [[ "$CI_XCODEBUILD_ACTION" == archive ]]; then
  # Runner uses FLUTTER_BUILD_NUMBER for CFBundleVersion. Leave signing to Xcode.
  bundle "_${bundler}_" exec flutter build ios --config-only --release --no-codesign \
    --no-pub --build-number="${CI_BUILD_NUMBER:?Missing Xcode Cloud build number}"
  grep -Fxq "FLUTTER_BUILD_NUMBER=$CI_BUILD_NUMBER" ios/Flutter/Generated.xcconfig || {
    echo 'error: Generated iOS build number differs from Xcode Cloud.' >&2
    exit 1
  }
fi

for file in ios/Flutter/Generated.xcconfig \
  ios/Pods/Target\ Support\ Files/Pods-Runner/Pods-Runner-{frameworks,resources}-Release-{input,output}-files.xcfilelist; do
  if [[ ! -s "$file" ]]; then
    echo "error: Missing build input: $file" >&2
    exit 1
  fi
done
cmp ios/Podfile.lock ios/Pods/Manifest.lock
git diff --exit-code -- pubspec.lock Gemfile.lock ios/Podfile.lock
