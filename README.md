# Leaf Itch.io Pak

Leaf-Itchio-Pak is UMRK's Leaf-only hard fork of
[carroarmato0/NextUI-Itchio-Pak](https://github.com/carroarmato0/NextUI-Itchio-Pak).
It browses itch.io, downloads compatible games and soundtracks, and integrates
them with the Leaf library. It supports the Miniloong Pocket 1 (`mlp1` on stock
firmware, `mlp1-xylem` on Leaf 1.0) and the Anbernic RG DS Plus
(`rgdsplus-xylem` on Leaf 1.0).

This project is unofficial and is not affiliated with or endorsed by itch.io.
It is an optional app: it is not included in Leaf's default package, staged-app
set, release archive, or bootstrap flow.

## Features

- Browse, search, filter, and sort itch.io console-homebrew feeds.
- Download free/pay-what-you-want uploads without an account, or games you own
  after signing in with itch.io by scanning a QR code.
- Support GB, GBC, GBA, NES, Mega Drive, Pico-8, and PlayStation (`PSX`).
- Inspect ZIP and 7z archives before extraction, including mixed ROM/music
  archives and multi-file Pico-8 games.
- Install PlayStation CHD, PBP, CUE/BIN, ISO, IMG, MDF, TOC, CBN, and M3U sets.
- Choose either mounted SD card and an optional folder inside the canonical
  Leaf ROM or Music root.
- Generate source-local Jawaka artwork under
  `Images/<system>/<ROM stem>.png`, then request a library rescan.
- Publish new downloads' itch.io titles through Jawaka metadata, independent of
  whether safe standalone ROM filenames are physically renamed.
- Preserve animated GIFs in the catalogue/detail UI while using a bounded PNG
  frame for launcher art.
- Download soundtracks for Disco Boy without requiring or installing Disco Boy.
- Manage installed files, app-owned artwork, unified names, saves, and states.
- Keep a usable timestamped catalogue cache when itch.io is unavailable.
- Use Catastrophe's box model and Leaf appearance/input/runtime contracts as the
  only production GUI path.

See the [user guide](docs/user-guide.md) for controls, settings, storage,
security, and troubleshooting.

![Leaf Itch.io main list](docs/screenshots/main-list.png)

## Installation

Pak Rat is the primary distribution route for a public release. The app must
not be added to Pak Rat until the repository plan's complete non-store and
local-store verification gates pass. Until that final publication phase, it
will not appear in the production Pak Rat catalogue.

Once published:

1. Open Pak Rat in Leaf.
2. Find **Itch.io** and install it.
3. Return to Leaf's Apps list and launch **Itch.io**.

The manual fallback is the archive for your device attached to the
[matching GitHub release](https://github.com/Utility-Muffin-Research-Kitchen/Leaf-Itchio-Pak/releases)
(`Itch-io.mlp1-xylem.pak.zip` for the Miniloong Pocket 1 or
`Itch-io.rgdsplus-xylem.pak.zip` for the RG DS Plus). Both need Leaf 1.0. Leaf
0.14 gets no more updates; its last version of Itch.io is
[0.2.0](https://github.com/Utility-Muffin-Research-Kitchen/Leaf-Itchio-Pak/releases/tag/v0.2.0). Verify the published SHA-256, extract the
archive, and copy its single `Itch-io.pak` directory to `Apps/<board>/` on the
Leaf SD card:

```sh
unzip Itch-io.mlp1-xylem.pak.zip
rm -rf "$LEAF_SD/Apps/mlp1/Itch-io.pak"
cp -R Itch-io.pak "$LEAF_SD/Apps/mlp1/"
```

Replace `mlp1` with `rgdsplus` on the RG DS Plus. `$LEAF_SD` above means the
mounted root of the Leaf card, not a device-side hardcoded path. App updates do
not remove downloads or durable settings because those live outside the pak
directory. Restart Leaf's launcher or reboot after a manual install so Jawaka
rescans Apps. The package requires Jawaka `0.5.5` or newer and rejects
unsupported platforms.

To try a build on a unit, stage it over SSH from the sibling `Leaf` checkout:

```sh
make -C ../Leaf xylem-stage XYLEM_STAGE_FLAGS="--pak $PWD/build/mlp1-xylem/package/Itch-io.pak"
```

That stages to an MLP1 at `10.61.0.1`. For an RG DS Plus, stage
`build/rgdsplus-xylem/package/Itch-io.pak` and add `XYLEM_PLATFORM=rgdsplus`.
Leaf's README lists the other options, such as `XYLEM_HOST` and the SSH key.

Staging doesn't add the app to Leaf's release zips; users install it through
Pak Rat.

## Essential controls

| Control | Main behavior |
| --- | --- |
| D-pad Up/Down | Move selection or scroll text |
| D-pad Left/Right | Page or alphabetical jump; change the selected value where applicable |
| A | Open, select, toggle, or confirm |
| B | Back/cancel; exit only from the main list |
| Start | Open Settings from the main list or a game detail screen; on a content warning, open Content Moderation |
| Select | Open Filter on the main list; apply changes inside Filter |
| L1/R1 | Previous/next sort on the main list; page long lists or change gallery image on other screens |
| L2/R2 | Previous/next platform category on the main list |
| X | Manage an installed game from its detail screen; dismiss an update notice on the main list |
| Y | Clear staged search/filter values on the Filter screen |
| Menu | Reserved for Leaf; it does not exit or navigate the app |

Footer hints show the active subset. The standard Catastrophe keyboard is used
for search. On stock `mlp1`, short and long power-button presses use the app's
Jawaka-protected power flow while a transfer is active. On Xylem, Leaf's daemon
owns sleep and power off, so the app disables its own power key handler.

## Storage and dual SD cards

The pak consumes Leaf's sourced runtime environment. It never discovers cards
by scanning arbitrary mount points or writes into the release-managed
`.system/leaf` tree.

With **ROM Location** on **Auto**, downloads use the primary source and
canonical system directory. With **ROM Location** on **Ask**, the picker lists
both configured sources but disables a card that is not actually mounted. A
chosen subfolder is sandboxed below that source's canonical system root and may
be remembered per system. ROMs and their launcher artwork always remain on the
same source:

```text
Roms/<system>/<optional folders>/<game files>
Images/<system>/<ROM stem>.png
```

The same source-aware rule applies to both `/mnt/sdcard` and
`/media/sdcard1` on the stock MLP1 layout, but code and package scripts use
`SDCARD_PATHS`, `ROMS_PATHS`, `IMAGES_PATHS`, and the other Leaf variables
instead of relying on those example mounts.

After a committed ROM download, rename, deletion, or artwork repair, the app
asks Jawaka for a non-destructive library rescan. It never opens or edits
Jawaka's `library.db` itself. New downloads attach the itch.io title to that
request; Leaf displays a manual name first, then the imported title, then the
scanned filename. Existing downloads are not backfilled automatically.

## Soundtracks and Disco Boy

**Music Download** defaults to **Off** and can be changed to:

- **Auto**: include supported music and write to the primary Music root;
- **Ask**: choose which music entries to install;
- **Off**: ignore soundtrack entries.

When music is enabled, **Music Location** can use the primary root automatically
or ask for a mounted card and folder. Disco Boy is optional and is not installed
or launched by this pak. Open or relaunch Disco Boy after a download so its
normal library scan sees the new files.

## Sign in with itch.io and physical security

Anonymous browsing and free downloads do not need an account. Signing in
enables the Owned filter and downloads of games already in your itch.io
library.

Sign in from **Start > Settings > itch.io Account**, or press **A** on a paid
game. Scan the QR code with your phone, check that itch.io shows the same
short code as the handheld, then approve Leaf. No password is typed on the
handheld, and nothing needs to be copied.

itch.io then gives the app a key, which is stored in App Data on the SD card.
Before the first sign-in, the app warns that POSIX storage can request
owner-only mode, but FAT32 cannot protect the file from someone with physical
access to the card. The key is not encrypted at rest and never appears on
screen. Keys, authorization values, cookies, signed download URLs, account
names, and known runtime roots are redacted from local logs.

**Sign Out** clears the key and the owned-game cache without deleting installed
content. itch.io has no way for the app to revoke the key, so delete it from
your itch.io account's API keys if the card is lost. Earlier releases stored a
typed API key; this release removes it on first start and asks you to sign in.

## Content-warning defaults

Warnings do not remove files or silently hide matching games. They place a
confirmation screen in front of flagged detail content. The defaults are:

| Category | Default |
| --- | --- |
| **Adult Content** (adult and suggestive tags) | **Blocked** |
| **Heavy Themes** | **Blocked** |
| **Substance Use** | **Blocked** |
| **Queer Content** (LGBTQ+ tags) | **Allowed** |

**Blocked** puts that confirmation screen in front of a matching game's
details, and it names the categories that matched. **Allowed** shows the
details directly. You can change each category under **Settings > Content
Moderation**, and the individual tags of every category except **Substance
Use**. These tag-based advisories are best effort; itch.io authors control
their own tags and descriptions.

## App data, logs, and privacy

Durable state is stored under `$USERDATA_PATH/Itch-io`:

| File | Purpose |
| --- | --- |
| `config.json` | Settings and the itch.io sign-in key, when signed in |
| `games_cache.json` | Timestamped public catalogue cache |
| `owned_cache.json` | URLs found through successful key validation |
| `inventory.json` | App-managed downloads, source identities, and artwork ownership |

Logs are local at `$LOGS_PATH/itchio-pak.log` and rotate before startup. The
stock Leaf defaults resolve these to `.userdata/mlp1/Itch-io` and
`.userdata/mlp1/logs/itchio-pak.log` at the primary SD root. Settings displays
the resolved App Data path. No telemetry or UMRK network endpoint exists.

Every request to itch.io identifies the app as `Leaf-Itchio-Pak/<version>` with
this project's URL, and sends no device or account details in that header. If
itch.io asks the app to slow down, it pauses requests to that server and retries
a few times. A catalogue refresh that stays rate limited stops early: the
systems it finished show their new games, and the others keep the games you
already had. If a download server asks the app to slow down, the download
waits, gets a fresh link once and tries again. If that is refused too, the
download stops and asks you to wait a minute before you try again.

**Log Level** defaults to **Info**. **Debug** is intended for a short
reproduction of network/download failures; the same secret and private-path
redaction applies at both levels.

## Build and test

Native macOS work requires Go 1.27 or newer, `pkg-config`, SDL2, SDL2_image,
SDL2_ttf, and a sibling `../Catastrophe` checkout. Device packages require
Docker or Podman.

```sh
make test
make test-race
make test-native
make native
make mac
make run-mac
make cat-fixture-snapshots
make cat-main-list-snapshots
make cat-input-snapshots
make package-platform PLATFORM=mlp1
make package-platform PLATFORM=mlp1-xylem
make package-platform PLATFORM=rgdsplus-xylem
make dist-pakrat
make package-smoke
make package-smoke-xylem
make package-smoke-all
```

`make test` and `make test-race` include the durable Cat-only/remnant audit.
`make test-native` runs the untagged race suite, which is the only one that
covers the Catastrophe download flows and workers. You can override
`CATASTROPHE_DIR`, `XYLEM_CATASTROPHE_DIR`, `MLP1_TOOLCHAIN_IMAGE`,
`XYLEM_IMAGE`, `GO_IMAGE`, and `CONTAINER_RUNTIME`. Unknown package platforms
fail closed.

Each `make package-platform PLATFORM=<platform>` stages
`build/<platform>/package/Itch-io.pak/`. Stock `mlp1` writes
`build/mlp1/Itch-io.mlp1.pak.zip`. The Xylem targets fetch the pinned
Catastrophe commit into `build/deps/` unless you set `XYLEM_CATASTROPHE_DIR`,
compile with the pinned `XYLEM_IMAGE`, and write `dist/Itch-io.<platform>.pak.zip`.
Run `make dist-pakrat` to build the two ZIP archives of a release under `dist/`
with `dist/SHA256SUMS`. The stock `mlp1` package is no longer released.

The archive contains one `Itch-io.pak/` root and only regular FAT32-safe files.
It excludes source, build caches, user state, debug profiles, and unsupported
platform libraries.

The root `pakrat.json` is the app-owned Pak Rat submission contract. Release
builds are locked by `release-lock.json`; a `v0.x` tag runs `package-smoke-all`
with the digest-pinned images and creates a draft GitHub Release containing all
three ZIP archives and `SHA256SUMS`. Publishing that draft and adding the
production storefront row remain manual verification gates.

## Architecture and provenance

The Catastrophe CGo bridge is the sole owner of SDL initialization, rendering,
input, presentation, and shutdown. Retained Go catalogue/download workers are
headless backends and cannot be selected as an alternate UI. See the
[bridge contract](docs/catastrophe-bridge.md) and
[screen primitives](docs/catastrophe-primitives.md).

The original icon's editable source and generator live in the private
`umrk-assets` aggregate while this repository vendors the release PNG for
offline builds. Its exact source revision, export command, license, and hashes
are recorded in [icon provenance](docs/icon-provenance.md). The screenshots are
captured on an MLP1; how to retake them is in
[docs/screenshots](docs/screenshots/README.md).

This repository preserves upstream history through release `v1.0.19`, commit
`42171a5a764ff341d581b6e3ec6cd02adb936eb7`. See
[UPSTREAM.md](UPSTREAM.md) for the audit ledger, [LICENSE](LICENSE) for the MIT
license, and [THIRD-PARTY-LICENSES.md](THIRD-PARTY-LICENSES.md) for bundled
dependency/asset notices. Upstream changes are reviewed and selectively
cherry-picked or reimplemented; merge compatibility is not promised because
the runtime, filesystem, renderer, input, power, and release contracts differ.

The original project disclosed AI assistance. UMRK retains that disclosure and
records its own agent-assisted changes through Git history and review.

## Repository boundaries

- Product code, build logic, and packaging stay in this repository.
- Leaf may dispatch explicit build/stage targets but does not include this app
  in its default payload.
- Catastrophe remains a generic C UI/runtime toolkit with no app-specific Go
  binding or workaround.
- Pak Rat submission metadata is app-owned; the public storefront row is added
  only after exact-artifact device verification.
