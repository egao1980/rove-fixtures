;;;; A hand-written hook combines its own binding with fixtures through
;;;; CALL-WITH-FIXTURES.

(defpackage #:rove-fixtures/tests/combine
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs #:*hand* #:combine-fix))
(in-package #:rove-fixtures/tests/combine)

(each-around (run)
  (let ((*hand* t))
    (call-with-fixtures '(combine-fix) run)))

(deftest hand-written-hook-with-fixtures
  (ok *hand*)
  (ok (integerp (fixture-value 'combine-fix))))
