# Plan: sqcart as its own package

Status: **published, 2026-12-25** (steps 1 to 3 and 5; step 4 later). Asked by Jesse on 2026-12-24.

## Jesse's words

> Where does sqcart come from? it doesnt seems to be a bundle.

`pkg install sqcart` and `pkg search sqcart` found nothing: the `sqcart`
command came only inside the squared-pg package. Asked whether it should be
split out, his answer:

> Give it its own package

## Where it stands

- sqcart's CLI is `v3/tools/sqcart3.cpp` in squared-netizen/sqcart, built as
  `sqcart3` by `v3/build.lua`. It had no release tag.
- The squared-pg recipe compiles it from the sqcart commit squared-pg pins
  (`SQCART_VERSION`) and installs it as `share/squared-pg/sqcart`, with the
  link `bin/sqcart`. sqpg itself never runs it: sqpg links `sq.cart`. The
  copy is there for its user.
- One index serves sqterm and sqIDE (sqterm's `packages` release), so a
  package added here reaches both.

## Research: a file that moves to another package

The one hard part is `bin/sqcart` changing owner on phones that already have
it, with `pkg upgrade`.

- **Debian (dpkg)** marks the new owner `Replaces:` the old one. dpkg then
  never deletes a file another installed package now lists, when the old
  package is upgraded or removed. Packagers complain mostly when `Replaces`
  is forgotten: the upgrade fails on "trying to overwrite".
- **Termux** uses the same apt and dpkg, so the same fields (`Replaces`,
  `Breaks`); its build scripts set them by hand when a binary moves.
- **pacman** refuses a file two packages list, unless the new owner is
  installed in the same transaction that removes it from the old one.

What pkg does today (`sq_app/pkg/pkg.cpp`, pkg 5):

- `pkg upgrade` installs, in the index's order, what each package needs and
  then the package (`install_needs`, then `install_available`).
- An upgrade deletes every file the old version listed and the new one does
  not (`cmd_install`), whoever else lists it. There is no `Replaces`.
- The unpacker removes a file or link before it writes its own, so a new
  package overwriting another's file is fine.

So with the obvious recipes (sqcart owns `bin/sqcart`, squared-pg stops
listing it and needs sqcart), `pkg upgrade` would install sqcart, then
upgrade squared-pg, and the upgrade would delete `bin/sqcart` as an old file
of squared-pg's. The `pkg` doing the upgrade is the one already installed
(pkg 4 on Jesse's phone), so a fix in a new pkg does not reach this upgrade.

## End goal

- `pkg install sqcart` installs the command `sqcart`, in sqterm and sqIDE.
- One copy: squared-pg's package no longer builds or carries its own.
- Every phone keeps a working `sqcart` through `pkg update && pkg upgrade`,
  whatever pkg it runs.
- `sqcart` says `sqcart` in its usage and errors.

Extension options, later: sqcart in the APK (`bundled=yes`), if Jesse wants
it there from the first start; a `sqcart --version`.

## The plan

1. **sqcart** (squared-netizen/sqcart): its usage and errors say `sqcart`
   (they said `sqcart3`); the build target stays `sqcart3`, beside the
   deprecated 2.0 tool (sqcart PR 25). Then its first release tag,
   `v3.0.0`, for the format it writes, so the recipe takes a release, as
   sqedit's does. GitHub refused that tag from here; Jesse pushed it from
   his phone on 2026-12-26 (the recipe took the commit, 64143dc, until then).
2. **The sqcart package** (`packages/sqcart/recipe.sh`): GitHub's archive of
   that tag, built as sqedit is (sqmake, clang 23, the sysroot and runtimes
   packages), with `v3/build.lua`. Not in the APK.
   - `share/sqcart/sqcart`: the program.
   - `bin/sqcart`: a link to `../share/sqcart/sqcart`.
3. **squared-pg's package**: stops building sqcart3, needs sqcart
   (`packages/needs`), and for now keeps one file: the same link,
   `bin/sqcart` to `../share/sqcart/sqcart`. Both packages list an identical
   link, so whichever installs last changes nothing, and the upgrade of
   squared-pg no longer counts `bin/sqcart` as an old file. Every pkg
   upgrades safely. squared-pg's version stays 0.1.0-alpha.13: its recipe
   changes its key, and `pkg upgrade` sees that. No squared-pg release is
   needed; squared-pg's own bundle (`tools/release.lua`) keeps sqcart beside
   sqpg.
4. **Later: a Replaces of pkg's own.** pkg stops deleting, on an upgrade or a
   remove, a file another installed package lists (dpkg's rule, without a
   field to write). Once that pkg has been out for a while, squared-pg drops
   its copy of the link. Until then `pkg remove squared-pg`, with an older
   pkg, would take `bin/sqcart` with it; `pkg install sqcart` puts it back.
5. **Tool groups** (`pkg-tool-groups.md`): sqcart is a member of
   `squared-sdk`, with sqmake, sqedit, sqdrive, sqgui, squared and
   squared-pg. Groups themselves are still to plan.

## On the phone

```sh
pkg update && pkg upgrade
pkg info sqcart
sqcart
```
