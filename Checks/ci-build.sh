#!/bin/bash
# Keep the full build log and expose distinct Xcode errors in the check summary.
set -euo pipefail
log="$RUNNER_TEMP/tenderwhile-$1.log"
xcodebuild -project TenderWhile.xcodeproj -scheme TenderWhile \
  -configuration "$1" -destination "$2" CODE_SIGNING_ALLOWED=NO build 2>&1 | tee "$log" || {
  result=$?
  awk '
    /error:|fatal error:|Undefined symbols|[Ll]inker command failed|[Cc]ommand .* failed|[Ss]egmentation fault/ {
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
