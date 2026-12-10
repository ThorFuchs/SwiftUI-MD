#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# NR10.5 R0 trait probe. Usage: run-trait-probe.sh swiftpm|xcode-macos|xcode-ios OUTDIR
# Prints, per consumer:
#   NR105R0 <Consumer> traits=<compiled traits> engines=<linked engine modules>   (swiftpm, xcode-macos)
#   NR105R0_BUILT <Consumer> modules=<engine modules built>                       (xcode-ios)
#   NR105R0_FETCH <Consumer> swift-highlight=yes|no
set -euo pipefail
mode="$1"; out="$2"
here="$(cd "$(dirname "$0")" && pwd)/Traits"
mkdir -p "$out"
for consumer in ConsumerDefault ConsumerNone ConsumerHighlight; do
  dir="$here/$consumer"
  case "$mode" in
    swiftpm)
      (cd "$dir" && swift build -q && "$(swift build --show-bin-path)/$consumer")
      checkouts="$dir/.build/checkouts" ;;
    xcode-macos|xcode-ios)
      dd="$out/dd-$mode-$consumer"
      if [ "$mode" = xcode-macos ]; then destination='platform=macOS'; else destination='generic/platform=iOS Simulator'; fi
      (cd "$dir" && xcodebuild -scheme "$consumer" -destination "$destination" -derivedDataPath "$dd" \
        CODE_SIGNING_ALLOWED=NO build > "$out/$mode-$consumer.log" 2>&1) || { tail -40 "$out/$mode-$consumer.log"; exit 1; }
      if [ "$mode" = xcode-macos ]; then
        "$dd/Build/Products/Debug/$consumer"
      else
        products="$dd/Build/Products/Debug-iphonesimulator"
        modules=$(for m in SwiftHighlight AppleOnlyEngine; do
          if [ -n "$(find "$products" -maxdepth 2 -name "$m.swiftmodule" -print -quit)" ]; then echo -n "$m,"; fi; done)
        echo "NR105R0_BUILT $consumer modules=${modules%,}"
      fi
      checkouts="$dd/SourcePackages/checkouts" ;;
  esac
  if [ -d "$checkouts" ] && ls "$checkouts" | grep -qi '^swift-highlight$'; then fetched=yes; else fetched=no; fi
  echo "NR105R0_FETCH $consumer swift-highlight=$fetched"
done
