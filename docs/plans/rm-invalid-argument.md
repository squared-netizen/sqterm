# Fix: rm fails with "Invalid argument"

Status: **fixed in the coreutils recipe, 2026-12-24** (this note, then the
recipe change in the same pull request). Confirm on the phone after
`pkg upgrade`.

## What Jesse saw

In sqterm on his phone (Android 16, API 36, aarch64), 2026-12-24:

    ~ > rm ~/.git-credentials.lock ~/.git-credentials
    rm: cannot remove '/data/user/0/dev.squared.sqterm/files/home/.git-credentials.lock': Invalid argument
    rm: cannot remove '/data/user/0/dev.squared.sqterm/files/home/.git-credentials': Invalid argument

The day before, in sqgame's player folder, `rm -r sq_app/assets/dev`
failed the same way and `rm -rf sq_app/assets/dev` worked. So it is not
these two files, the lock or the folder: every `rm` without `-f` typed in a
terminal fails, and `-f` gets past it.

## Why

- **rm asks first.** GNU rm (coreutils 9.8, `src/remove.c`) asks whether
  to remove a write-protected file when it is not given `-f` and its input
  is a terminal. To learn whether the file is write-protected it calls
  `faccessat(dirfd, name, W_OK, AT_EACCESS)`; when that fails with anything
  but EACCES, rm reports "cannot remove" with that error and moves on. With
  `-f`, or input from a pipe, it never asks, so it never calls it.
- **bionic refuses the flag.** Android's libc (bionic, `faccessat.cpp`) implements `faccessat` itself
  and rejects every flag (`AT_EACCESS`, `AT_SYMLINK_NOFOLLOW`) with EINVAL.
  Its reasons: apps have no setuid programs, so the effective ids always
  equal the real ones, and the symlink flag is a glibc extension. The
  kernel's own `faccessat` takes no flags; `faccessat2` (Linux 5.8) does,
  and bionic does not use it.
- **We met it before.** bash's recipe hit the same refusal on 2026-11-21
  (every `[ -x ]`, `-r` and `-w` came out false) and was built with
  `ac_cv_func_faccessat=no`, which sends bash to `access()`.
- **Not the other ideas.** No seccomp refusal (that would be ENOSYS or a
  killed process, and `rm -f` uses the same unlinkat); nothing in sqterm or
  squared wraps file calls (the app runs zsh and coreutils as ordinary
  processes); the files are ordinary dotfiles.

The same flag is passed in three more places in coreutils 9.8:

- `src/copy.c`, `writable_destination`: mv's (and cp's) question before it
  overwrites a file it cannot write. In a terminal, `mv` onto such a file
  would report the same error.
- gnulib's `lib/euidaccess.c`: `euidaccess` is `faccessat(..., AT_EACCESS)`
  wherever `faccessat` exists. coreutils' `test` and `[` use it for `-r`,
  `-w` and `-x`, so `/usr/bin/[ -w file ]` was always false (zsh's own
  `[`, a builtin, was not affected).
- gnulib's `lib/canonicalize.c`, `file_accessible`: whether a name
  exists, for `realpath`, `readlink -f` and `readlink -e`. Found by the
  build check below on CI's first build, 2026-12-24.

## How others handle it

- **Termux** builds GNU coreutils for the same libc (its recipe passes
  `gl_cv_host_operating_system=Android`, as ours does) and ships it as an
  essential package. GNU's coreutils itself carries nothing for bionic's
  refusal.
- **gnulib** offers its own `faccessat` when the system has none, built on
  `euidaccess` and `fchdir` or `/proc/self/fd`: the slower path.

## Choices

1. **Drop the flag where it is passed (chosen).** Four one-line patches in
   the recipe (`sqedit sub --expect 1`), the call still the system's.
   Correct on Android: an app's effective ids are its real ones, so
   `AT_EACCESS` asks nothing extra. Then the recipe searches `src/` and
   `lib/` for any call left that passes `AT_EACCESS` and fails the build if
   one is found, so a coreutils upgrade that adds one fails in CI, not on
   the phone.
2. **`ac_cv_func_faccessat=no`, as bash.** One line, the same as bash's
   recipe, but it switches gnulib to its own `faccessat` for every caller
   in coreutils (the `/proc/self/fd` or `fchdir` path, slower and a wider
   change than the bug), and needs the whole build checked again.
3. **A forced-include wrapper that strips the flag.** Covers any call
   without knowing where it is, but gnulib's headers want `config.h` first,
   and a macro over a libc name is the kind of surprise the squared rules
   avoid.

Option 1 keeps the fast path (RAM and speed come first), changes only the
four calls, and the build check keeps it honest.

## Plan

1. Recipe: the four patches and the check (`packages/coreutils/recipe.sh`).
2. CI builds coreutils (its key changes with the recipe) and adds the new
   archive to the `packages` release on merge.
3. On the phone: `pkg upgrade coreutils`, then the check below.
4. Not in scope: the two stuck files in `~` are Jesse's to remove once rm
   works.

## The check on the phone

    pkg upgrade coreutils
    touch ~/rm-check && rm ~/rm-check && echo rm ok
    touch ~/rm-check && chmod a-w ~/rm-check && echo n | rm -i ~/rm-check; ls ~/rm-check

The second line prints `rm ok`. The third asks "remove write-protected
regular empty file?", answered n, so the file is still listed;
`rm -f ~/rm-check` clears it.
