notary_profile="${SYZR_NOTARY_PROFILE:-syzr-notary}"

notarize() {
  submission="$(xcrun notarytool submit "$1" --keychain-profile "$notary_profile" --wait 2>&1)" || true
  echo "$submission"

  if ! echo "$submission" | grep -q 'status: Accepted'; then
    submission_id="$(echo "$submission" | awk '/^ *id:/ { print $2; exit }')"
    [ -n "$submission_id" ] \
      || fail "notarytool submit failed (is the '$notary_profile' keychain profile stored? see docs/RELEASING.md)"
    xcrun notarytool log "$submission_id" --keychain-profile "$notary_profile" || true
    fail "notarization of $1 was not accepted"
  fi
}
