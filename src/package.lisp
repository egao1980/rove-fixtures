(defpackage #:rove-fixtures
  (:use #:cl)
  (:export #:deffixture
           #:yield
           #:with-fixture
           #:with-fixtures
           #:call-with-fixtures
           #:fixture-value
           #:use-fixtures
           #:use-system-fixtures
           ;; conditions
           #:fixture-error
           #:fixture-error-name
           #:fixture-definition-error
           #:fixture-did-not-yield
           #:fixture-yielded-twice
           #:undefined-fixture
           #:fixture-not-active)
  (:documentation "Named, reusable test fixtures for Rove, on its exported around hooks."))
