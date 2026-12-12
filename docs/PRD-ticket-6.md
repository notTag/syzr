# PRD — mise config file (Ticket #6)

Branch: `t6-create-a-mise` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t6`
Status after PRD: → Development (no UI/UX, no design pass, see §8)

## 1. What we're building

A `mise.toml` at the repo root that defines five tasks — `build`, `test`, `bundle`, `run`, `clean` —
as thin wrappers over the commands the repo already uses. No new scripts, no toolchain pinning.

## 2. Who it's for

- Contributors working on SYZR locally
- Agents running in the swimlane pipeline (Development, Review) that need one known command per
  action instead of rediscovering `scripts/*.sh` vs plain `swift build`

## 3. Problem it solves

Today the entry points are split: `swift build` (no script), `scripts/test.sh` (adds
CommandLineTools framework/rpath flags when Xcode isn't selected — plain `swift test` fails there),
`scripts/bundle.sh` (release build + `build/SYZR.app` + ad-hoc codesign), and no clean step. A new
contributor or agent can easily run plain `swift test` and hit the CLT linker failure. `mise tasks`
gives a single, self-describing list.

## 4. How it works

### 4.1 File: `mise.toml` (repo root)

```toml
min_version = "2026.9.0"

[tasks.build]
description = "Debug build (swift build)"
run = "swift build"

[tasks.test]
description = "Run SyzrCoreTests via scripts/test.sh; extra args pass through (mise run test -- --filter ConfigTests)"
run = "scripts/test.sh"

[tasks.bundle]
description = "Release build → build/SYZR.app, ad-hoc signed (scripts/bundle.sh)"
run = "scripts/bundle.sh"

[tasks.run]
description = "Debug build, then launch the Syzr binary in the foreground"
depends = ["build"]
run = ".build/debug/Syzr"

[tasks.clean]
description = "Remove .build/ and build/; refuses extra args"
run = "sh -c 'test $# -eq 0 && rm -rf .build build' clean"
```

Implementer may adjust wording; the shape above is the contract.

### 4.2 Behavior details

- **Arg passthrough** — mise appends args after `--` to the task's `run` command (verified on
  installed mise 2026.9.4: `mise run t -- --filter "A B"` → `cmd --filter 'A B'`). No `usage`
  spec or `{{arg}}` templating needed. `scripts/test.sh` already forwards `"$@"` to `swift test`.
- **Exit codes** — mise propagates the task's exit status, so `mise run test` fails when tests fail.
- **Working dir** — mise runs tasks from the config root; scripts also `cd` to repo root themselves.
- **`run` task** — uses `.build/debug/Syzr` directly (not `swift run`) so it reuses the `build`
  dependency's output without a second build step. Runs in the foreground; Ctrl-C quits. Accessibility
  permission for a raw debug binary is the terminal's, not SYZR.app's — expected, note in description
  or feature-map is enough.
- **`clean`** — only `.build` and `build`; never touches `Package.resolved` or anything else.
  mise appends extra args to `run`, so the task fails on any instead of passing them to `rm`.
- **`min_version`** — `2026.9.0` (installed is 2026.9.4). Older mise errors out instead of
  misreading the file. Verified accepted by 2026.9.4.
- **Trust** — first use in a checkout/worktree needs `mise trust` once (standard mise behavior for a
  repo config). No `mise.local.toml`.

### 4.3 Docs

Add a `## Dev tooling — #6` section to `feature-map.md`:
- `mise tasks` lists build/test/bundle/run/clean — `mise.toml`
- First use per checkout/worktree: `mise trust`
- `scripts/test.sh`, `scripts/bundle.sh` remain the source of truth; mise only wraps them

## 5. Out of scope

- `[tools]` Swift pinning — Swift on macOS comes from Xcode/CLT; a mise-managed toolchain doesn't
  match how the app is built and signed. Revisit if Linux CI appears.
- CI workflow, git hooks, linters/formatters
- Any change to `scripts/*.sh`
- `mise.local.toml`, env vars, `.tool-versions`

## 6. Acceptance criteria

1. `mise tasks` lists `build`, `test`, `bundle`, `run`, `clean`, each with a description
2. `mise run build` succeeds from a clean checkout
3. `mise run test` runs SyzrCoreTests and exits non-zero on failure;
   `mise run test -- --filter ConfigTests` runs only that filter
4. `mise run bundle` produces `build/SYZR.app`
5. `mise run clean` removes `.build/` and `build/` and nothing else (`git status` clean after)
6. `scripts/test.sh` and `scripts/bundle.sh` run directly, unchanged
7. Only `mise trust` needed on first use; documented in `feature-map.md`

## 7. Verification (manual, Development lane)

```sh
mise trust
mise tasks
mise run clean && mise run build
mise run test
mise run test -- --filter ConfigTests
mise run bundle && ls build/SYZR.app
mise run clean && git status --porcelain   # expect empty
```

No automated test — config file only; the checks above are the test.

## 8. Design decision

No UI/UX surface (dev tooling only) → next lane is Development, not Design.

## 9. Open questions

None.
