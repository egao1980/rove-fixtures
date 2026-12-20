(defsystem "rove-fixtures"
  :version "0.1.0"
  :description "Named, reusable test fixtures for Rove, built on its around hooks"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ("rove")
  :pathname "src"
  :serial t
  :components ((:file "package")))
