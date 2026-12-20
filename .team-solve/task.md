---
system: rove-fixtures
test-system: rove-fixtures/tests
brief: /Users/nikolaimatiushev/Projects/cl-workspace/lane-cl-stack-rove-fixtures/docs/capabilities/testing.md
---

# rove-fixtures 0.1.0: named fixtures on Rove's around hooks (cl-stack#1000)

Brief: the section "Named fixtures (`rove-fixtures`) — pytest fixtures role" of the
testing brief (API, conditions and restarts, locked decisions table, out of scope).
The rest of that file is about the Rove fork itself: read-only context.

Given (do not change their meaning): `src/package.lisp` (the exports) and
`src/conditions.lisp` (the condition classes and readers). Implement every stub
in `src/fixtures.lisp` (`not-implemented` goes away); more source files are fine,
listed in `rove-fixtures.asd`.

Tests: `tests/` (sealed). Rove runs the test packages in file order;
`tests/after-test.lisp` checks what the hooks of the earlier packages did, and
`tests/defs.lisp` puts `use-system-fixtures` around the whole run.

Locked constraints:
- Only Rove's exported interface: `rove:each-around`, `rove:suite-around`,
  `rove:system-around` (and the rest of what `rove` exports). No `rove::` or
  `rove/core/...` internals, no `find-symbol`.
- Dependencies: `rove` only. Portable Common Lisp (SBCL, CCL, ECL, ABCL): no
  implementation packages, no threads library.
- `yield` is split at macroexpansion time (#79 shape; see the brief): the forms
  after it are a teardown closure under `unwind-protect`.
- Errors are the given conditions, with the restarts the brief names
  (`use-value` on `undefined-fixture` and `fixture-not-active`).
- Reference for the `deffixture` / `yield` / `with-fixture` shape only:
  fukamachi/rove PR #79, `core/fixture.lisp` (it had scopes on `deffixture`;
  this library does not).
- `.asd` version stays 0.1.0, `:author "Nikolai Matiushev"`.
- Update README.md with the API and one example per form; tests not needed there.
