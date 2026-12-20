;;;; Teardown levels of one fixture (rove-fixtures#1): YIELD nested in LET splits
;;;; teardown into levels; an error in an inner level still runs the outer ones.

(defpackage #:rove-fixtures/tests/levels
  (:use #:cl #:rove #:rove-fixtures))
(in-package #:rove-fixtures/tests/levels)

(defvar *log* '()
  "Each test binds it; the fixtures below push to it.")

(defun log-of ()
  (reverse *log*))

(deffixture inner-level-fails ()
  (let ((x 1))
    (push (list :setup x) *log*)
    (yield x)
    (push :inner-teardown *log*)
    (error "inner teardown failed"))
  (push :outer-teardown *log*))

(deffixture three-levels-fail ()
  (let ((a :a))
    (let ((b :b))
      (yield (list a b))
      (error "innermost teardown failed"))
    (push (list :middle-teardown a) *log*))
  (push :outer-teardown *log*))

(deffixture middle-level-fails ()
  (let ((a :a))
    (let ((b :b))
      (yield (list a b))
      (push (list :inner-teardown b) *log*))
    (error "middle teardown failed"))
  (push :outer-teardown *log*))

(deffixture levels-ok ()
  (let ((a :a))
    (let ((b :b))
      (yield (list a b))
      (push (list :inner-teardown b) *log*))
    (push (list :middle-teardown a) *log*))
  (push :outer-teardown *log*))

(deftest inner-level-error-runs-outer-level
  (let ((*log* '()))
    (ok (signals (with-fixture (x inner-level-fails) (declare (ignore x)))
                 'error)
        "the teardown error still propagates")
    (ok (equal '((:setup 1) :inner-teardown :outer-teardown) (log-of)))))

(deftest innermost-error-runs-every-outer-level
  (let ((*log* '()))
    (ok (signals (with-fixture (x three-levels-fail) (declare (ignore x)))
                 'error))
    (ok (equal '((:middle-teardown :a) :outer-teardown) (log-of)))))

(deftest middle-level-error-runs-outer-level
  (let ((*log* '()))
    (ok (signals (with-fixture (x middle-level-fails) (declare (ignore x)))
                 'error))
    (ok (equal '((:inner-teardown :b) :outer-teardown) (log-of)))))

(deftest levels-run-inner-to-outer
  (let ((*log* '()))
    (ok (equal '(:a :b) (with-fixture (x levels-ok) x)))
    (ok (equal '((:inner-teardown :b) (:middle-teardown :a) :outer-teardown)
               (log-of)))))

(deftest body-error-runs-every-level
  (let ((*log* '()))
    (ok (signals (with-fixture (x levels-ok)
                   (declare (ignore x))
                   (error "boom"))
                 'error))
    (ok (equal '((:inner-teardown :b) (:middle-teardown :a) :outer-teardown)
               (log-of)))))

(deftest failed-level-still-tears-down-other-fixtures
  (let ((*log* '()))
    (with-fixture (y levels-ok)
      (declare (ignore y))
      (ignore-errors (with-fixture (x inner-level-fails) (declare (ignore x)))))
    (ok (equal '((:setup 1) :inner-teardown :outer-teardown
                 (:inner-teardown :b) (:middle-teardown :a) :outer-teardown)
               (log-of)))))
