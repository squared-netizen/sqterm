# sqcart 3.0.0: the Squared Cartridge 3.0 tool, MIT. Reads, writes, packs
# and signs .sq cartridges: check, ls, cat, info, unpack, new, put, rm, mv,
# truncate, compact, pack, create and keygen. Jesse's own tool in place of
# zip (2026-12-24: "use sqcart instead of zip").
#
#   share/sqcart/sqcart  one static program (libc++ linked in; only
#                        Android's libc, libm and libdl at run time),
#                        sqcart's sqcart3, under the name it is typed as
#   bin/sqcart           a link to it. squared-pg's package lists the same
#                        link while pkg still deletes, on an upgrade, a file
#                        another package lists (docs/plans/sqcart-package.md)
#
# Once only inside squared-pg's package; its own since 2026-12-24 ("Give it
# its own package"). C++23 modules (`import std`), so built as sqedit is: by
# a clang 23 for the build machine (LLVM_BIN), against the sysroot package
# (bionic) and the runtimes package (libc++ 23 and its std.cppm), with
# sqcart's own v3/build.lua and sqmake (packages/sqmake.sh). zstd, yyjson,
# Monocypher and squared's sq.data and sq.errors are vendored in its
# repository. GitHub's archive of its tag, checked by its sha256 (v3.0.0,
# sqcart's first release tag: the commit that makes it say sqcart, sqcart
# PR 25).

version=3.0.0
license=MIT
file=sqcart-$version.tar.gz
url=https://github.com/squared-netizen/sqcart/archive/refs/tags/v$version.tar.gz
sha256=2c50844aab87318abdfbd6a2302179c48194361c9d980a3fab6eee0c18e4c182
top=sqcart-$version
# "SUB URL SHA256": sqmake, for the build machine (its tools/bootstrap.sh).
extra="
sqmake https://github.com/squared-netizen/sqmake/archive/refs/tags/v0.14.0.tar.gz 3343334ee4de10b68d1641d396ce5947d93e7ad6760d10e49942ec93ce8a2a1a
"
depends="sysroot runtimes"
inputs=packages/sqmake.sh
bundled=no
keep="bin/sqcart share/sqcart share/licenses/sqcart"

recipe_build() {
  . "$ROOT/packages/sqmake.sh"
  local here=${dest%/dest}
  sq_host_sqmake "$extra_sqmake"
  sq_android_tools
  # The source is only read: everything is built in $here/obj.
  sq_android_build "$src/v3" "$here/obj" sqcart3
  local share=$dest$SQ_PREFIX/share/sqcart
  mkdir -p "$share" "$dest$SQ_PREFIX/bin"
  cp "$here/obj/sqcart3" "$share/sqcart"
  sq_android_program "$share/sqcart"
  ln -sf ../share/sqcart/sqcart "$dest$SQ_PREFIX/bin/sqcart"
}

recipe_after() {
  local to=share/licenses/sqcart tp=$src/third_party
  mkdir -p "$to"
  cp "$src/LICENSE" "$to/LICENSE"
  cp "$tp/squared-data/LICENSE" "$to/squared-data.LICENSE"
  cp "$tp/squared-errors/LICENSE" "$to/squared-errors.LICENSE"
  cp "$tp/zstd-1.5.7/LICENSE" "$to/zstd.LICENSE"
  cp "$tp/yyjson-0.12.0/LICENSE" "$to/yyjson.LICENSE"
  cp "$tp/monocypher-4.0.3/LICENCE.md" "$to/monocypher.LICENCE.md"
}
