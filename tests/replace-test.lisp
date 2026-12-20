;;;; One each-around per package: USE-FIXTURES replaces a hand-written hook
;;;; defined before it.

(defpackage #:rove-fixtures/tests/replace
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs #:*hand* #:replace-fix))
(in-package #:rove-fixtures/tests/replace)

(each-around (run)
  (let ((*hand* t))
    (funcall run)))

(use-fixtures :each replace-fix)

(deftest use-fixtures-replaces-earlier-hook
  (ng *hand* "the hand-written hook no longer runs")
  (ok (integerp (fixture-value 'replace-fix))))
