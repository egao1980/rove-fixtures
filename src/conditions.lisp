(in-package #:rove-fixtures)

(define-condition fixture-error (error)
  ((name :initarg :name :initform nil :reader fixture-error-name
         :documentation "The fixture name, or NIL."))
  (:report (lambda (condition stream)
             (format stream "Fixture error~@[ in ~S~]."
                     (fixture-error-name condition))))
  (:documentation "Base class of every rove-fixtures error."))

(define-condition fixture-definition-error (fixture-error)
  ((reason :initarg :reason :initform nil :reader fixture-definition-error-reason))
  (:report (lambda (condition stream)
             (format stream "Malformed fixture form~@[ for ~S~]~@[: ~A~]"
                     (fixture-error-name condition)
                     (fixture-definition-error-reason condition))))
  (:documentation "A malformed DEFFIXTURE, YIELD outside DEFFIXTURE, or a bad USE-FIXTURES scope.
Signalled at macroexpansion time."))

(define-condition fixture-did-not-yield (fixture-definition-error)
  ()
  (:report (lambda (condition stream)
             (format stream "The body of fixture ~S never calls YIELD."
                     (fixture-error-name condition))))
  (:documentation "A DEFFIXTURE body with no YIELD."))

(define-condition fixture-yielded-twice (fixture-definition-error)
  ()
  (:report (lambda (condition stream)
             (format stream "The body of fixture ~S calls YIELD more than once."
                     (fixture-error-name condition))))
  (:documentation "A DEFFIXTURE body with more than one YIELD."))

(define-condition undefined-fixture (fixture-error)
  ()
  (:report (lambda (condition stream)
             (format stream "No fixture named ~S." (fixture-error-name condition))))
  (:documentation "A fixture name with no DEFFIXTURE, signalled at setup.
Restart USE-VALUE: a fixture name to set up instead."))

(define-condition fixture-not-active (fixture-error)
  ()
  (:report (lambda (condition stream)
             (format stream "Fixture ~S is not active here." (fixture-error-name condition))))
  (:documentation "FIXTURE-VALUE outside every active instance of the name.
Restart USE-VALUE: the value to return."))
