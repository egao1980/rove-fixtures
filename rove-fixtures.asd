(defsystem "rove-fixtures"
  :version "0.1.2"
  :description "Named, reusable test fixtures for Rove, built on its around hooks"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ((:version "rove" "0.14.0"))
  :pathname "src"
  :serial t
  :components ((:file "package")
               (:file "conditions")
               (:file "fixtures"))
  :in-order-to ((test-op (test-op "rove-fixtures/tests"))))

;;; Package order matters: rove runs the packages in file order, and
;;; after-test.lisp checks what the hooks of the earlier packages did.
(defsystem "rove-fixtures/tests"
  :depends-on ("rove-fixtures" (:version "rove" "0.14.0"))
  :pathname "tests"
  :serial t
  :components ((:file "defs")
               (:file "core-test")
               (:file "levels-test")
               (:file "each-test")
               (:file "suite-test")
               (:file "replace-test")
               (:file "combine-test")
               (:file "after-test"))
  :perform (test-op (o c)
                    (unless (symbol-call :rove :run c)
                      (error "Tests failed: ~A" (component-name c)))))
