# Note: tool groups in pkg

Status: **a request from Jesse, 2026-12-18; not planned yet.** It gets the
usual research and plan (squared `docs/guidelines/planning.md`) before any
code.

## Jesse's words

> i actually only ever download the 11mb sqIDE and just run pkg update
> install on the tools i need. Make a note in pkg that i want to add tool
> groups as an action or verb we can type on the command line. for example
> if i type install clang-all it should juat inatall the full tool chain.
> And pkg install squared-sdk installs all squared. tools, common lib, etc.

## What it asks for

- **Groups by name.** `pkg install clang-all` installs the whole clang
  toolchain; `pkg install squared-sdk` installs all of squared: the tools,
  the common library and the rest.
- **The way he works:** a small sqIDE download (about 11 MB), then
  `pkg update` and `pkg install` for what he needs. Groups make that one
  command per need.

## Questions for the plan

- Where a group is defined: in the index CI publishes (beside each
  package's version, key and needs), or in the recipes.
- Whether a group is a package of its own (with only needs) or a separate
  kind of entry, and how `pkg list`, `pkg search` and `pkg info` show it.
- What `pkg remove clang-all` does: remove every member no other installed
  package needs, or refuse.
- The members of `clang-all` and `squared-sdk`. Known so far for
  `squared-sdk`: sqcart, its own package since 2026-12-24
  (`sqcart-package.md`), with sqmake, sqedit, sqdrive, sqgui, squared and
  squared-pg.

`pkg` lives in `sq_app/pkg/pkg.cpp` here; sqIDE carries the same file, so
the change lands in both.
