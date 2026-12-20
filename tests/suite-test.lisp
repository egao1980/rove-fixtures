;;;; USE-FIXTURES :SUITE: one instance around the whole package run.

(defpackage #:rove-fixtures/tests/suite
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs #:event-count #:suite-fix))
(in-package #:rove-fixtures/tests/suite)

(use-fixtures :suite suite-fix)

(defvar *first* nil)

(deftest suite-first
  (ok (integerp (fixture-value 'suite-fix)))
  (setf *first* (fixture-value 'suite-fix)))

(deftest suite-second
  (ok (and *first* (eql *first* (fixture-value 'suite-fix)))
      "the same instance for every deftest of the package")
  (ok (= 1 (event-count :setup 'suite-fix)))
  (ok (= 0 (event-count :teardown 'suite-fix))))
