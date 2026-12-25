#!/bin/bash
# Keep the full build log and expose distinct Xcode errors in the check summary.
set -euo pipefail
log="$RUNNER_TEMP/tenderwhile-$1.log"
bundle="$(mktemp -d "$RUNNER_TEMP/build.XXXXXX")/result.xcresult"
# Limit simultaneous frontend processes on hosted Macs and identify each failed file.
xcodebuild -jobs 3 -resultBundlePath "$bundle" -project TenderWhile.xcodeproj -scheme TenderWhile \
  -configuration "$1" -destination "$2" CODE_SIGNING_ALLOWED=NO SWIFT_ENABLE_BATCH_MODE=NO build 2>&1 | tee "$log" || {
  result=$?
  if [[ -d "$bundle" ]]; then
    xcrun xcresulttool get build-results --path "$bundle" | python3 -c '
import json, sys
for issue in json.load(sys.stdin).get("errors", [])[:8]:
    detail = " ".join(issue.get(key) or "" for key in ("targetName", "sourceURL", "message"))
    print("::error::" + " ".join(detail.split())[:1000].replace("%", "%25"))
' || echo "Could not read the Xcode report."
  fi
  awk '
    /The following build commands failed:/ { failed=1; next }
    (failed && /SwiftCompile|SwiftEmitModule/) || /Stack dump|While evaluating request|While type-checking|While emitting|Please submit a bug|signal [0-9]+|Assertion failed|error:|fatal error:|Undefined symbols|[Ll]inker command failed|[Cc]ommand .* failed|[Ss]egmentation fault/ {
      if (!seen[$0]++ && count++ < 10) {
        gsub(/%/, "%25")
        gsub(/\r/, "%0D")
        print "::error::" substr($0, 1, 1200)
      }
    }
    END {
      if (!count) print "::error::Xcode stopped without a compiler diagnostic. Check the build log."
    }
  ' "$log"
  exit "$result"
}
