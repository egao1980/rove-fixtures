# rove-fixtures

Named, reusable test fixtures for [Rove](https://github.com/fukamachi/rove), built only on Rove's exported around hooks (`rove:each-around`, `rove:suite-around`, `rove:system-around`). Depends on `rove` only, version 0.14.0 or later (the first with `each-around`); portable Common Lisp. An older Rove is refused at load with ASDF's `missing-dependency-of-version`. Upstream Rove has the hooks, but its `rove.asd` still says 0.10.0, so ASDF refuses a source checkout of it too.

Tracking issue: [cl-stack#1000](https://github.com/egao1980/cl-stack/issues/1000).

```lisp
(defpackage #:myapp/tests
  (:use #:cl #:rove #:rove-fixtures))
```

## API

All symbols below are exported from `rove-fixtures`.

### `deffixture name (dependency*) [docstring] form*`

Defines or replaces the fixture NAME and returns NAME. The body calls `(yield [value])` exactly once: as a top-level form of the body, or nested only in `let`, `let*`, `progn` or `locally`. Forms before `yield` are setup, forms after it are teardown. Teardown runs on any exit (error, `throw`, `return-from`) and sees the setup's lexical bindings. A `yield` nested in a `let` splits teardown into levels (forms after `yield` inside the `let`, then forms after the `let`); they run inner to outer, and an error in one level still runs the outer ones before it propagates.

Each dependency is a fixture name. The variable of the same name holds that fixture's value in setup and teardown.

```lisp
(deffixture tmp-dir ()
  "A fresh directory, deleted afterwards."
  (let ((dir (make-temp-dir)))
    (yield dir)
    (delete-directory-tree dir)))

(deffixture repo (tmp-dir)
  (yield (init-repo tmp-dir)))
```

### `yield`

Only valid inside a `deffixture` body. `(yield)` hands NIL to the wrapped code.

```lisp
(deffixture quiet ()
  (let ((old *verbose*))
    (setf *verbose* nil)
    (yield)
    (setf *verbose* old)))
```

### `with-fixture (var name) form*`

Sets up a fresh instance of NAME, binds VAR to its value, runs the forms (which may start with declarations), tears down. Returns the forms' values.

```lisp
(deftest writes-file
  (with-fixture (dir tmp-dir)
    (ok (probe-file dir))))
```

### `with-fixtures ((var name)*) form*`

Like `with-fixture` for several fixtures: sets up left to right (like `let*`), tears down right to left.

```lisp
(with-fixtures ((dir tmp-dir) (r repo))
  (ok (repo-root-p r dir)))
```

### `call-with-fixtures names thunk`

The function behind the macros. NAMES is an evaluated list. Calls THUNK with no arguments inside the fixtures and returns its values.

```lisp
(call-with-fixtures '(tmp-dir repo)
                    (lambda () (fixture-value 'repo)))
```

### `fixture-value name`

The value of the innermost active instance of NAME.

```lisp
(with-fixture (dir tmp-dir)
  (declare (ignore dir))
  (fixture-value 'tmp-dir))
```

### `use-fixtures scope name*`

Names are not evaluated. `:each` defines the current package's `rove:each-around` (a fresh instance per `deftest`); `:suite` its `rove:suite-around` (one instance per package run).

```lisp
(use-fixtures :each tmp-dir)
(use-fixtures :suite test-db)
```

### `use-system-fixtures system name*`

Defines `rove:system-around` for SYSTEM: one instance per run of the system's tests. Rove's rule holds: the form must sit in a file of that system.

```lisp
(use-system-fixtures "myapp/tests" test-db)
```

To combine fixtures with your own hook, write the hook by hand around `call-with-fixtures`:

```lisp
(rove:each-around (run)
  (let ((*mode* :strict))
    (call-with-fixtures '(tmp-dir) run)))
```

## Behaviour

- **Active:** an instance is active from its `yield` until the wrapped code exits, not during its own setup or teardown. The active set is a dynamic binding: per thread.
- **Fresh vs reused:** `with-fixture`, `with-fixtures`, `call-with-fixtures` and `use-fixtures` always set up a new instance; the innermost one wins for `fixture-value`. A dependency reuses the innermost active instance of its name; otherwise one is set up around the dependent and torn down after it.
- **Teardown:** reverse order of setup. Every instance that yielded is torn down, also when a later setup or an inner teardown signals. A fixture whose setup signals is not torn down.
- **One hook per package:** Rove keeps one `each-around` and one `suite-around` per package. `use-fixtures` replaces an earlier hook of that scope, a hand-written one included.
- **Limits:** special (dynamic) bindings made around `yield` in setup are not in effect in the test; lexical ones are kept for teardown. The `yield` check is syntactic: a macro that expands into `yield` is not seen.

## Conditions and restarts

All are subclasses of `fixture-error` (an `error`; reader `fixture-error-name`, the fixture name or NIL).

- `fixture-definition-error`: a malformed `deffixture` (misplaced `yield`, a non-symbol name or dependency), `yield` outside `deffixture`, or a `use-fixtures` scope other than `:each` / `:suite`. Signalled at macroexpansion time. Subclasses: `fixture-did-not-yield`, `fixture-yielded-twice`.
- `undefined-fixture`: no `deffixture` for the name, signalled at setup. Restart `use-value`: a fixture name to set up instead.
- `fixture-not-active`: `fixture-value` outside every active instance. Restart `use-value`: the value to return.
- A dependency cycle signals a plain `fixture-error` at setup.

```lisp
(handler-bind ((undefined-fixture (lambda (c) (use-value 'tmp-dir c))))
  (with-fixture (dir missing-fixture) dir))

(handler-bind ((fixture-not-active (lambda (c) (use-value :default c))))
  (fixture-value 'test-db))
```

## License

MIT
