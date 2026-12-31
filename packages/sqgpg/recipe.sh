# sqgpg: squared's gpg (squared/openpgp/tool), MIT. Keys, signatures and
# encrypted files together with GnuPG's and everyone else's: squared's
# docs/programmer/openpgp.md. git signs and checks with it once told
# (git config --global gpg.program sqgpg). Its keys are in
# ~/.local/share/sqgpg; nothing of it runs in the background.
#
#   bin/sqgpg  one static program (libc++ linked in; only Android's
#              libc, libm and libdl at run time)
#
# Built with sqmake, as sqconsole is: squared's build/squared.lua (platform
# "host", the null graphics backend) and the SDK's toolchain, from the
# squared sqterm carries (SQUARED_REV); sqmake v0.14.1 bootstrapped first for
# the build machine (packages/sqmake.sh), from the source sources.lock
# records as sqgpg@.

version=1.0.0
license=MIT
git=https://github.com/squared-netizen/sqmake
tag=v0.14.1
file=
top=
depends="sysroot runtimes"
# squared changes only by tools/vendor_framework.sh, which writes SQUARED_REV.
inputs="SQUARED_REV squared/build/squared.lua squared/build/toolchain.lua packages/sqmake.sh"
bundled=no
keep="bin/sqgpg share/licenses/sqgpg"

recipe_build() {
  local bin=${LLVM_BIN:-/usr/lib/llvm-23/bin}
  [ -x "$bin/clang++" ] || { echo "no clang 23 at $bin (set LLVM_BIN)" >&2; return 1; }
  local here=${dest%/dest}
  local sysroot=$here/../sysroot/dest$SQ_PREFIX/share/sysroot rt=$here/../runtimes/dest$SQ_PREFIX
  [ -d "$sysroot/usr/include" ] || { echo "no sysroot at $sysroot (build sysroot first)" >&2; return 1; }
  # 1. sqmake, for this machine (packages/sqmake.sh: its tools/bootstrap.sh).
  . "$ROOT/packages/sqmake.sh"
  sq_host_sqmake "$src"
  # 2. sqgpg, for Android: a build.lua beside a copy of squared, as
  #    sqconsole's recipe has it; what it is made of is squared.lua's to say.
  local work=$here/work
  rm -rf "$work" && mkdir -p "$work"
  cp -R "$ROOT/squared" "$work/squared"
  cat > "$work/build.lua" <<'LUA'
toolchain.sdk("squared/build/toolchain.lua")
squared_settings = {root = "squared", platform = "host", graphics = "null"}
include("squared/build/squared.lua").sqgpg{flags = {"-O2"}}
LUA
  ( cd "$work" &&
    env -u CFLAGS -u CXXFLAGS -u CPPFLAGS -u LDFLAGS -u CXX -u CC \
      SQ_LLVM_BIN="$bin" SQ_SYSROOT="$sysroot" SQ_RUNTIMES="$rt" SQ_API="$SQ_API" \
      "$SQ_HOST_SQMAKE" -j"$JOBS" )
  mkdir -p "$dest$SQ_PREFIX/bin"
  cp "$work/build/sqgpg" "$dest$SQ_PREFIX/bin/sqgpg"
  # What it is: an arm64 Android program that needs no C++ library.
  "$bin/llvm-readelf" -h "$dest$SQ_PREFIX/bin/sqgpg" | "$SQEDIT" match -q -F AArch64
  "$bin/llvm-readelf" -l "$dest$SQ_PREFIX/bin/sqgpg" | "$SQEDIT" match -q -F /system/bin/linker64
  ! "$bin/llvm-readelf" -d "$dest$SQ_PREFIX/bin/sqgpg" | "$SQEDIT" match -q '"NEEDED" (!"c++" .)* "c++"'
}

recipe_after() {
  local to=share/licenses/sqgpg
  mkdir -p "$to"
  # squared's (sqterm's LICENSE is the same text; squared/ carries none).
  cp "$ROOT/LICENSE" "$to/LICENSE"
  # Ed25519, X25519 and Argon2 are Monocypher's (BSD-2-Clause or CC0).
  local mono=$ROOT/squared/third_party/sqcart/third_party/monocypher-4.0.3 f
  for f in "$mono"/LICEN*; do cp "$f" "$to/monocypher.LICENSE"; done
}
