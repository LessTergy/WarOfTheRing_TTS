# Tabletop Simulator Mod for War of the Ring: Second Edition

This project is a community-contributed open source mod for
[Tabletop Simulator][1], emulating some features and game play of
[War of the Ring][2].
The [Russian edition on Steam Workshop][3] is based on
[War of the Ring 2E by DevKev][5]. Develop both editions on `master`.
The `lang-ru` branch is an archive. Each [edition profile](docs/build-localization.md)
selects assets and placement adjustments for its map.

The [Star Wars: Legion mod for Tabletop Simulator][4] inspired this project's
build workflow. We keep Lua scripts, XML layouts, and game objects in separate
files and assemble them into a single Tabletop Simulator save.

[1]: https://store.steampowered.com/app/286160/Tabletop_Simulator/
[2]: https://boardgamegeek.com/boardgame/115746/war-of-the-ring-second-edition
[3]: https://steamcommunity.com/sharedfiles/filedetails/?id=3174790136
[4]: https://github.com/swlegion/tts
[5]: https://steamcommunity.com/sharedfiles/filedetails/?id=1831369203


## Contributing

As a community run project, artwork, scripting, table design and more is a 100%
volunteer project, and we could use your support! You will need the following
tools to make _most_ (but not all) contributions to the mod:

1. Git on PATH for cloning and installing the GitHub dependencies.
2. [Node.js](https://nodejs.org/) with npm. Tested on Windows with Node.js 24.21.0 and npm 11.19.0.
3. [Luacheck](#checking-lua) for the Lua checks.
4. [Tabletop Simulator][1] for manual playtesting.

You'll notice we do _not_ store the "save file" (JSON) in this repository, as
historically that made concurrent edits and collaboration much more difficult:
instead we have a series of scripts that "compile" it on demand from individual
scripts and objects.

> _WARNING_: Currently only Windows-based development is fully supported.

### First checkout

Open the repository root on `master`. Run `npm ci` to install the versions
in `package-lock.json`. This replaces the checkout's `node_modules` directory.
The installation needs access to npm and GitHub. Set up Luacheck as described
below, then run these checks before opening the table.

```sh
npm run lint
npm run lint:lua
npm run validate
npm run analyze
```

ESLint reports existing formatting issues as warnings. The Lua check fails
on new warnings. See the [build and recovery guide](docs/build-system.md)
for the verification sequence and expected output.

### Build an edition

**Save your table edits outside `dist/` before building.** On `master`,
`npm start` builds both editions. Plain `npm run compile` still builds
`dist/WarOfTheRing.json` directly from the source tree.

On `master`, select an edition to build into a dedicated folder.

```sh
npm run compile -- --lang en  # dist/en/WarOfTheRing.json
npm run compile -- --lang ru  # dist/ru/WarOfTheRing.json
```

Each command replaces only the selected edition on success. Edit shared
content in `mod/src` and language-specific values in `mod/locales`.
Before editing positions, confirm which map shows the problem and whether the
change should apply to EN, RU or both. Check placement on each affected map.

To make the builds available in TTS:

```sh
# Build both editions and expose them in Saves/TTSDevLink/en and ru.
npm start

# Update just the Russian edition.
npm start -- --lang ru
```

For subsequent updates, you can just use compile on-demand:

```sh
# Rebuild the English edition linked by npm start.
npm run compile -- --lang en

# Optional, instruct TTS to reload automatically.
npm run compile -- --lang en --reload
```

Windows uses the current Documents folder, including OneDrive redirection.
For a custom location use `npm start -- --tts-home "<Tabletop Simulator folder>"`.
An existing link to `dist` is reused. In a regular `TTSDevLink` folder, the
command creates edition links alongside existing saves. A conflicting link
or directory at an edition path stops setup.

### Following a scripted action

Start with the [game flow](docs/game-flow.md) to trace a button press from
the Game Panel to the next phase. Check [modes and expansions](docs/expansions.md)
for deck changes and player roles. Before renaming an object or editing a
label, review the [Lua and UI conventions](docs/scripting-conventions.md).

### Checking Lua

Run `npm run test:rules` to exercise the compiled EN and RU scripts under
Lua 5.2 without TTS. Follow the [one-time uv and Lupa setup](docs/build-system.md#игровые-тесты)
before the first offline run.

Install [Luacheck 1.2.0](https://github.com/lunarmodules/luacheck/releases/tag/v1.2.0)
on PATH. On Windows you can also place the release executable in
`dist/luacheck.exe`. Run `npm run lint:lua` from the repository root.
It checks Lua 5.2 syntax and reports new warnings in both `.lua` and
`.ttslua` sources. See the [baseline policy](docs/project-context.md#проверка-lua).

### Editing shared sources

The CLI blocks `npm run extract` to protect the shared tree. Make permanent
edits in the project. The extractor runs on isolated copies in round-trip
tests. The following recovery notes cover previous imports.

### Recovery

Before replacing existing files, extraction prints the path
to a backup under `mod/.wotr-backup-*/`. A failed replacement triggers a
rollback. If the process was interrupted or you want to undo the import,
copy the affected files from that run's backup to their matching paths
under `mod/src/`. Check newly created files separately. The backup covers
only replaced files. Keep the rest of the source tree in place.

### Inspect the mod without opening TTS

Run `npm run validate` for a read-only check of the object tree, script
dependencies and handler references. A missing file, Lua parse error or
broken handler reference produces a nonzero exit code. Dynamic targets
and repeated GUIDs are reported for review and do not block validation.

Run `npm run analyze` for the same checks and four local reports under
`docs/generated/en/` and `docs/generated/ru/`. Each run replaces the reports
for the selected editions.

| Report | Contents |
| --- | --- |
| `objects.json` | Object paths, parents, states, card IDs and repeated GUIDs |
| `dependencies.json` | Files and include links for each owner |
| `handlers.json` | Definitions, call sites, matching functions and reasons for review |
| `assets.json` | HTTP(S) addresses, every source location and computed addresses for review |

Both commands work offline. In `assets.json`, look up a URL in `assets` and
follow its `uses` to the owning object, source file and field. For example,
one atlas can appear on many cards. Use `profileKey` to find localized values
in `mod/locales`. The inventory does not test availability.

Both commands check both profiles by default. Append `-- --lang ru` or
`-- --lang en` for one edition. To inspect a separate
source tree, pass its manifest, e.g. `npm run validate -- ../ru/mod/src/WarOfTheRing.json`.
If reading or parsing fails, existing reports may describe an earlier run.

### Check external assets

Run `npm run validate:assets` to contact public HTTP(S) hosts for both profiles.
Append `-- --lang ru` or `-- --lang en` for one edition. Profile reports go to
`docs/generated/asset-checks/en/` and `docs/generated/asset-checks/ru/`.
For another copy use `npm run validate:assets -- ../ru/mod/src/WarOfTheRing.json`.
This command builds a fresh inventory in memory and prints results to the console.
It does not modify the mod. Use Node.js 24 as tested in this project.

Each unique URL gets one check. The checker reads headers and samples up to
8 KiB for non-audio assets, including when a server rejects HEAD. Audio checks
use HEAD only. A matching prefix cannot establish that an entire file is intact.
The checker runs at most four checks concurrently, allows three redirects and
uses a 10-second deadline per method including redirects. Temporary failures can
trigger one retry. A longer Retry-After leaves the check incomplete.

| Result | Meaning |
| --- | --- |
| `ok` | Recognized file prefix or audio metadata |
| `broken` | Missing or empty resource, HTML page or recognizable wrong format |
| `unverified` | Access denied, rate limit, timeout, server failure, unsafe destination or inconclusive content |

For problems, follow the first source location in the console or find every
use in `assets.json` after running `npm run analyze` on the same tree. Exit
code 0 means all checks passed, 1 means at least one confirmed defect, and 2
means incomplete checks or a command error without a confirmed defect.

Each profile run writes a dated report. Match the filename printed by the
command and check `checkedAt` before using it. See the [PowerShell example](docs/build-system.md#проверка-внешних-ресурсов)
to trace a result to the object and field that use the URL.

To label reports for separate single-edition trees, pass one or more pairs of source revision and manifest.
Use the actual commit of each source tree. The tool records the supplied
revision and does not check out branches or verify the Git history.

```sh
npm run validate:assets -- --report 7ce5651 mod/src/WarOfTheRing.json --report 11a7fa6 ../ru/mod/src/WarOfTheRing.json
```

The checker shares requests across editions and writes a separate file per
edition in `docs/generated/asset-checks/`. Each report retains that edition's
source locations. A HEAD-only 404 for audio remains unverified because Steam
can return different results for HEAD and GET.

If a trusted local DNS proxy assigns addresses in 198.18.0.0/15 to public
hosts, append `--proxy-dns`. This exception applies only to DNS answers for
`steamusercontent-a.akamaihd.net` and `i.imgur.com` on standard ports.
It is disabled by default.

### Verify the build without opening TTS

Run `npm test` for the small fixtures and failure cases. The Windows tests
create temporary directory links. Run `npm run test:localized-build` for
profile isolation, current localized Lua modules and failed writes. To verify
the frozen migration saves, run `npm run test:localization` with the local
baseline files outside Git or pass the two historical EN and RU paths. Run
`npm run test:mod` for two full cycles on a temporary copy of each edition.
Append `-- --lang ru` or `-- --lang en` for one edition.
This checks the save data, the original source files byte for byte,
and whether shared marker scripts still receive module edits. Both commands
were tested with Node.js 24.21.0 on Windows.
