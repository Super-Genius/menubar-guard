# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0](https://github.com/Super-Genius/menubar-guard/compare/v1.0.3...v1.0.0) (2026-12-30)


### Features

* follow the local Dock edge and guard both axes at menu bar corners ([61a20fc](https://github.com/Super-Genius/menubar-guard/commit/61a20fcdb5866935a0d3fbfe335e3b3875346857))
* guard both Screen Sharing edges with a Control+Option override ([1b72baf](https://github.com/Super-Genius/menubar-guard/commit/1b72baf632d5c89c75a41bb6d9ff7a7d9526a199))
* keep the menu bar hidden over full-screen Screen Sharing ([e3d4b7e](https://github.com/Super-Genius/menubar-guard/commit/e3d4b7ee57bf9de8f944f5b55be5e81170ffcce9))
* make the edge guard override configurable and default to Shift ([8ce9250](https://github.com/Super-Genius/menubar-guard/commit/8ce92503bb0cbae75f3b7e9c34b69c3737a50204))
* send guarded edge hovers directly to Screen Sharing ([3b8088c](https://github.com/Super-Genius/menubar-guard/commit/3b8088cb60e3708d627c84155e74402f08b11650))


### Bug Fixes

* block the whole menu bar area on Macs with a notch ([#14](https://github.com/Super-Genius/menubar-guard/issues/14)) ([6c91e5f](https://github.com/Super-Genius/menubar-guard/commit/6c91e5fcb8dccc984796976916ae30c197a0639e))
* explain how to grant the permission again after a rebuild ([#4](https://github.com/Super-Genius/menubar-guard/issues/4)) ([926c123](https://github.com/Super-Genius/menubar-guard/commit/926c1232b8f89b474f63d8c29aeec1d35774553d))
* pick up the permission at once during install ([3e32f8d](https://github.com/Super-Genius/menubar-guard/commit/3e32f8dfd6d048bfbe14d9fc6c40fb46a45ba345))
* refuse injected libraries by signing with the hardened runtime ([0f56b95](https://github.com/Super-Genius/menubar-guard/commit/0f56b955f76a89a33b5bc162ce4223818eb068fc))


### Miscellaneous Chores

* release 1.0.0 ([#2](https://github.com/Super-Genius/menubar-guard/issues/2)) ([b437895](https://github.com/Super-Genius/menubar-guard/commit/b437895eabe1a290a9eb238509162820bd3a55c7))

## [1.0.3](https://github.com/tbaur/menubar-guard/compare/v1.0.2...v1.0.3) (2026-12-20)


### Bug Fixes

* refuse injected libraries by signing with the hardened runtime ([0f56b95](https://github.com/tbaur/menubar-guard/commit/0f56b955f76a89a33b5bc162ce4223818eb068fc))

## [1.0.2](https://github.com/tbaur/menubar-guard/compare/v1.0.1...v1.0.2) (2026-11-07)


### Bug Fixes

* block the whole menu bar area on Macs with a notch ([#14](https://github.com/tbaur/menubar-guard/issues/14)) ([6c91e5f](https://github.com/tbaur/menubar-guard/commit/6c91e5fcb8dccc984796976916ae30c197a0639e))

## [1.0.1](https://github.com/tbaur/menubar-guard/compare/v1.0.0...v1.0.1) (2026-10-16)


### Bug Fixes

* explain how to grant the permission again after a rebuild ([#4](https://github.com/tbaur/menubar-guard/issues/4)) ([926c123](https://github.com/tbaur/menubar-guard/commit/926c1232b8f89b474f63d8c29aeec1d35774553d))

## [1.0.0](https://github.com/tbaur/menubar-guard/compare/v0.1.0...v1.0.0) (2026-10-16)


### Miscellaneous Chores

* release 1.0.0 ([#2](https://github.com/tbaur/menubar-guard/issues/2)) ([b437895](https://github.com/tbaur/menubar-guard/commit/b437895eabe1a290a9eb238509162820bd3a55c7))

## [0.1.0] - 2026-10-15

### Added

- Keep the pointer out of a strip along the top edge while Apple's Screen Sharing is in front and full screen, so this Mac's hidden menu bar stays hidden.
- Move moves, drags, and button presses and releases, so clicks at the top reach the remote menu bar.
- Hold Shift to reach this Mac's menu bar.
- Leave parts of a top edge open where another display sits directly above it.
- Keep the strips through brief unreadable moments. Turn off at once when a read shows no full-screen window or another app comes to the front.
- Switch the event tap on only while the guard is on.
- Stay off while a display change is under way, while the session is inactive, and while the permission is missing. Restart for a fresh tap when the permission comes back.
- Turn the event tap back on at once after a timeout. Leave it off after a user-input disable from outside the program, and ignore the program's own switch-offs, which macOS reports the same way. Exit if it times out 3 times in 60 seconds or becomes invalid.
- Pick up the permission within a second or two, without a manual restart: when it arrives while waiting, restart in place through `exec`, so launchd's restart delay does not apply.
- GitHub Actions CI on macOS for tests, build, command-line and install-setting checks, and the login agent lint, plus `shellcheck` on Ubuntu. CodeQL scans the workflows when they change, and the Swift code weekly or on demand with a `make build`. Dependabot keeps the actions current.
- `make agent` builds and lints the login agent file without installing it.
- Releases through release-please. See `RELEASING.md`.
- `make install` waits for the permission when it is missing: it opens System Settings, asks you to type `yes` once it is on, then restarts the agent and confirms that it is running.
- Bound every Accessibility read with a 0.25 second timeout.
- Run only one copy at a time.
- `--margin`, `--verbose`, `--check`, `--version` and `--help` options. `--check` finds Screen Sharing even when it is not in front.
- Exit codes 0 to 4, and errors with the reason from macOS.
- `make install` for a per-user login agent, with checked `PREFIX`, `LABEL` and `MARGIN` settings. Also `uninstall`, `stop`, `status`, `logs`, `rotate-log`, `restart` and `check`.
