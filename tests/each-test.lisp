;;;; USE-FIXTURES :EACH: a fresh instance around every deftest.

(defpackage #:rove-fixtures/tests/each
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs #:*events* #:event-count #:each-fix))
(in-package #:rove-fixtures/tests/each)

(use-fixtures :each each-fix)

(defvar *first* nil)

(deftest each-first
  (ok (integerp (fixture-value 'each-fix)))
  (setf *first* (fixture-value 'each-fix))
  (ok (= 1 (event-count :setup 'each-fix)))
  (ok (= 0 (event-count :teardown 'each-fix))))

(deftest each-second
  (ok (integerp (fixture-value 'each-fix)))
  (ok (and *first* (/= *first* (fixture-value 'each-fix)))
      "a fresh instance for each deftest")
  (ok (member (list :teardown 'each-fix *first*) *events* :test #'equal)
      "the first test's instance was torn down after it")
  (ok (= 2 (event-count :setup 'each-fix))))
