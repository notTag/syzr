# PRD — Config code clean up: action explanations to JSON (Ticket #21)

Branch: `t21-config-code-clean` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t21`
Status after PRD: → Development (no UI/UX change, see §8)

## 1. What we're building

The 15 info-tip texts in `HotKeyAction.explanation` (`Sources/SyzrCore/ConfigEditing.swift:12-45`)
move out of a Swift `switch` into a JSON resource file. `explanation` becomes a lookup by
`rawValue`. The user sees the same text as before, byte for byte.

## 2. Who it's for

Whoever maintains SYZR. Changing a tip's wording means editing one JSON file, without touching
Swift logic. End users notice no difference.

## 3. Problem it solves

Copy and code are mixed. The `switch` is 33 lines of string literals inside an extension that also
holds label and binding logic. Wording edits show up as Swift diffs, and the file is harder to read.

## 4. How it works

### 4.1 JSON file

New `Sources/SyzrCore/Resources/ActionExplanations.json`: a flat object mapping each
`HotKeyAction.rawValue` to its text. It holds exactly the 15 current strings, copied unchanged.
Keep the key order the same as the `switch` so the diff is easy to review.

### 4.2 Package

`Package.swift`: `.target(name: "SyzrCore", resources: [.process("Resources")])`.

### 4.3 Lookup (`ConfigEditing.swift`)

- Remove the `switch`. No explanation string literals stay in the file
- Decode the JSON once into a `static let explanations: [String: String]`
- `explanation` returns `explanations[rawValue]`
- Missing file, bad JSON or a missing key is a programmer error. Fail with `preconditionFailure`
  and a message that names the file or key, so tests catch it. Never show an empty tip

### 4.4 Finding the resource bundle (verified risk, the plan changes here)

I checked the `Bundle.module` accessor that SwiftPM generates (Swift 6.3, scratch package). It
looks in only two places:

1. `Bundle.main.bundleURL/Syzr_SyzrCore.bundle`. For an app, that is the **root** of `SYZR.app`
2. The absolute `.build/...` path on the machine that built it

It never looks in `Contents/Resources`. That leads to two problems:

- If the bundle sits at the `.app` root, `codesign --strict` rejects the app (unsealed content in
  the bundle root)
- If the bundle sits in `Contents/Resources` and the code uses `Bundle.module`, the shipped app
  crashes on any other Mac. On the dev machine it **appears to work**, because of the fallback to
  the build path, so a local smoke test hides the bug

The fix is to resolve the bundle yourself and fall back to `.module`:

```swift
private static let resourceBundle: Bundle = {
    let shippedBundleURL = Bundle.main.resourceURL?
        .appendingPathComponent("Syzr_SyzrCore.bundle")
    let shippedBundle = shippedBundleURL.flatMap(Bundle.init(url:))
    return shippedBundle ?? .module
}()
```

- Shipped app: finds `SYZR.app/Contents/Resources/Syzr_SyzrCore.bundle`
- Tests and `mise run run`: there is no shipped bundle, so it uses `.module`, which finds the
  build path

### 4.5 `scripts/bundle.sh`

- Keep the first triple's `binary_directory` from the build loop. The resource bundle is the
  same for every arch, so it only needs one copy
- After `rm -rf "$app"`: `mkdir -p "$app/Contents/Resources"` and
  `cp -R "<first bin dir>/Syzr_SyzrCore.bundle" "$app/Contents/Resources/"`
- This has to happen before `codesign`

### 4.6 Tests (`Tests/SyzrCoreTests/ConfigEditingTests.swift`)

- New test in the `ActionExplanations` suite: the JSON's set of keys equals
  `Set(HotKeyAction.allCases.map(\.rawValue))`. That covers both missing and extra keys
- Read the keys through the same `static` table the code uses, so the test exercises the real load
  path
- The existing `everyActionHasItsOwnExplanation` and `centerExplanationMatchesLayout` tests stay
  as they are

## 5. Acceptance criteria

- `explanation` gives the same text as `main` for all 15 actions, byte for byte. Check it by
  dumping `HotKeyAction.allCases.map(\.explanation)` on both branches and diffing
- `ConfigEditing.swift` contains no explanation string literals
- The new key-parity test passes, and the existing `ActionExplanations` tests pass unchanged
- `mise run test` passes
- `mise run bundle`:
  - `build/SYZR.app/Contents/Resources/Syzr_SyzrCore.bundle/.../ActionExplanations.json` exists
  - `codesign --verify --strict build/SYZR.app` passes (the script already runs this check)
  - Launch the app and open Settings: hovering over an info icon shows its text
- Test that the app does not depend on the build dir: move `.build` aside (`mv .build .build.off`),
  launch `build/SYZR.app`, confirm the tips still show, then move `.build` back. This is the only
  local check that catches the crash described in §4.4

## 6. Risks

- Nested resource bundle and codesign. A data-only `.bundle` inside `Contents/Resources` should be
  sealed as part of the app's resources [~80% confidence; `codesign --verify --strict` in
  `bundle.sh` settles it]. If it fails, use the fallback: a Swift constants file that holds the
  JSON as a string literal, the same pattern as `Config.defaultJSON`. That needs no bundle and no
  `bundle.sh` change, and the copy still stays separate from the logic
- Notarization or Developer ID signing with `--options runtime`: a nested bundle with no code
  needs nothing extra. The same `bundle.sh` check covers it

## 7. Out of scope

- `label`, `notActiveNote` and any other strings. Only explanations, as the ticket says
- Localization (`.lproj`, `String(localized:)`)
- Loading the JSON at runtime from the user's config dir. The JSON ships with the app and users
  can't edit it

## 8. Design need

None. The visible text does not change, and there is no new UI, layout or state. Next lane rule 2
applies (no UI/UX component), so the ticket goes to Development.

## 9. Open questions

None.
