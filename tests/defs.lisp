;;;; Fixtures and the event log shared by the hook tests (each, suite,
;;;; replace, combine, after). No deftests here.

(defpackage #:rove-fixtures/tests/defs
  (:use #:cl #:rove-fixtures)
  (:export #:*events*
           #:note
           #:event-count
           #:*hand*
           #:each-fix
           #:suite-fix
           #:replace-fix
           #:combine-fix
           #:sys-fix))
(in-package #:rove-fixtures/tests/defs)

(defvar *events* '()
  "Events from the hook fixtures, newest first: (KIND FIXTURE N).")

(defvar *serial* 0)

(defvar *hand* nil
  "Bound to T by the hand-written around hooks.")

(defun note (kind fixture n)
  (push (list kind fixture n) *events*))

(defun event-count (kind fixture)
  (count-if (lambda (event)
              (and (eq kind (first event)) (eq fixture (second event))))
            *events*))

(deffixture each-fix ()
  (let ((n (incf *serial*)))
    (note :setup 'each-fix n)
    (yield n)
    (note :teardown 'each-fix n)))

(deffixture suite-fix ()
  (let ((n (incf *serial*)))
    (note :setup 'suite-fix n)
    (yield n)
    (note :teardown 'suite-fix n)))

(deffixture replace-fix ()
  (let ((n (incf *serial*)))
    (note :setup 'replace-fix n)
    (yield n)
    (note :teardown 'replace-fix n)))

(deffixture combine-fix ()
  (let ((n (incf *serial*)))
    (note :setup 'combine-fix n)
    (yield n)
    (note :teardown 'combine-fix n)))

(deffixture sys-fix ()
  ;; Wraps the whole run, so a new run starts with an empty log.
  (setf *events* '())
  (let ((n (incf *serial*)))
    (note :setup 'sys-fix n)
    (yield n)
    (note :teardown 'sys-fix n)))

;;; One instance of SYS-FIX around the whole test system run.
(use-system-fixtures "rove-fixtures/tests" sys-fix)
