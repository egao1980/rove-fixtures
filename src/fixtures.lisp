;;;; Contract stubs (cl-stack#1000). Replace with the implementation.
;;;; Rules: docs/capabilities/testing.md, section "Named fixtures".

(in-package #:rove-fixtures)

(defun not-implemented (what)
  (error "rove-fixtures: ~S is not implemented yet." what))

(defmacro yield (&optional value)
  (declare (ignore value))
  `(not-implemented 'yield))

(defmacro deffixture (name (&rest dependencies) &body body)
  (declare (ignore dependencies body))
  `',name)

(defun call-with-fixtures (names thunk)
  (declare (ignore names thunk))
  (not-implemented 'call-with-fixtures))

(defmacro with-fixture ((var name) &body body)
  (declare (ignore var name body))
  `(not-implemented 'with-fixture))

(defmacro with-fixtures ((&rest bindings) &body body)
  (declare (ignore bindings body))
  `(not-implemented 'with-fixtures))

(defun fixture-value (name)
  (declare (ignore name))
  (not-implemented 'fixture-value))

(defmacro use-fixtures (scope &rest names)
  (declare (ignore scope names))
  '(values))

(defmacro use-system-fixtures (system &rest names)
  (declare (ignore system names))
  '(values))
