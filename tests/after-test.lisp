;;;; Runs last (file order): checks what the hooks of the earlier packages did.

(defpackage #:rove-fixtures/tests/after
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs
                #:event-count #:each-fix #:suite-fix #:replace-fix #:combine-fix
                #:sys-fix))
(in-package #:rove-fixtures/tests/after)

(deftest each-instances-torn-down
  (ok (= 2 (event-count :setup 'each-fix)))
  (ok (= 2 (event-count :teardown 'each-fix))))

(deftest suite-instance-torn-down-once
  (ok (= 1 (event-count :setup 'suite-fix)))
  (ok (= 1 (event-count :teardown 'suite-fix))))

(deftest hook-fixtures-torn-down
  (ok (= 1 (event-count :teardown 'replace-fix)))
  (ok (= 1 (event-count :teardown 'combine-fix))))

(deftest package-fixtures-not-active-outside-their-package
  (ok (signals (fixture-value 'each-fix) 'fixture-not-active))
  (ok (signals (fixture-value 'suite-fix) 'fixture-not-active)))

(deftest system-fixture-still-active
  (ok (integerp (fixture-value 'sys-fix)))
  (ok (= 1 (event-count :setup 'sys-fix)))
  (ok (= 0 (event-count :teardown 'sys-fix))))
