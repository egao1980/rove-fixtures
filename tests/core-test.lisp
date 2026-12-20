;;;; WITH-FIXTURE, WITH-FIXTURES, CALL-WITH-FIXTURES, FIXTURE-VALUE,
;;;; dependencies, teardown on every exit, the conditions and restarts.

(defpackage #:rove-fixtures/tests/core
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:rove-fixtures/tests/defs #:sys-fix))
(in-package #:rove-fixtures/tests/core)

(defvar *log* '()
  "Each test binds it; the fixtures below push to it.")

(defun log-of ()
  (reverse *log*))

(defvar *serial* 0)

(deffixture fix-a ()
  "A docstring is allowed."
  (push :a-setup *log*)
  (yield :a)
  (push :a-teardown *log*))

(deffixture fix-b (fix-a)
  (push (list :b-setup fix-a) *log*)
  (yield (list :b fix-a))
  (push (list :b-teardown fix-a) *log*))

(deffixture fix-1 ()
  (push :1-setup *log*)
  (yield 1)
  (push :1-teardown *log*))

(deffixture fix-2 ()
  (push :2-setup *log*)
  (yield 2)
  (push :2-teardown *log*))

(deffixture counter ()
  (let ((n (incf *serial*)))
    (yield n)
    (push (list :counter-teardown n) *log*)))

(deffixture no-value ()
  (yield))

(defun peek-self ()
  (handler-case (fixture-value 'self-peek)
    (fixture-not-active () :not-active)))

(deffixture self-peek ()
  (push (list :setup (peek-self)) *log*)
  (yield :peeked)
  (push (list :teardown (peek-self)) *log*))

(deffixture wrapped ()
  (let* ((x 10)
         (y (* x 2)))
    (progn
      (locally
          (yield (list x y))
        (push (list :wrapped-teardown x y) *log*)))))

(deffixture broken-setup ()
  (push :broken-setup *log*)
  (error "setup failed")
  (yield :never)
  (push :broken-teardown *log*))

(deffixture broken-teardown ()
  (yield :bt)
  (error "teardown failed"))

(deffixture cycle-a (cycle-b)
  (yield :cycle-a))

(deffixture cycle-b (cycle-a)
  (yield :cycle-b))

(deffixture needs-missing (no-such-fixture)
  (yield :never))

;;; --- basics -------------------------------------------------------------

(deftest deffixture-returns-name
  (ok (eq 'redefined (eval '(deffixture redefined () (yield 1)))))
  (ok (eql 1 (with-fixture (x redefined) x)))
  (eval '(deffixture redefined () (yield 2)))
  (ok (eql 2 (with-fixture (x redefined) x))
      "a later DEFFIXTURE replaces the earlier one"))

(deftest with-fixture-binds-and-tears-down
  (let ((*log* '()))
    (ok (eq :a (with-fixture (a fix-a)
                 (push (list :body a) *log*)
                 a)))
    (ok (equal '(:a-setup (:body :a) :a-teardown) (log-of)))))

(deftest with-fixture-returns-all-values
  (let ((*log* '()))
    (ok (equal '(1 2 3) (multiple-value-list
                         (with-fixture (a fix-a)
                           (declare (ignore a))
                           (values 1 2 3)))))))

(deftest yield-without-value-gives-nil
  (ok (null (with-fixture (v no-value) v))))

(deftest yield-inside-let-progn-locally
  (let ((*log* '()))
    (ok (equal '(10 20) (with-fixture (w wrapped) w)))
    (ok (equal '((:wrapped-teardown 10 20)) (log-of))
        "teardown sees the setup's lexical bindings")))

(deftest with-fixtures-order
  (let ((*log* '()))
    (ok (equal '(1 2) (with-fixtures ((one fix-1) (two fix-2))
                        (push :body *log*)
                        (list one two))))
    (ok (equal '(:1-setup :2-setup :body :2-teardown :1-teardown) (log-of)))))

(deftest with-fixtures-empty
  (ok (eql 7 (with-fixtures () 7))))

(deftest call-with-fixtures-order-and-values
  (let ((*log* '()))
    (ok (equal '(1 2 :x)
               (multiple-value-list
                (call-with-fixtures '(fix-1 fix-2)
                                    (lambda ()
                                      (push :body *log*)
                                      (values (fixture-value 'fix-1)
                                              (fixture-value 'fix-2)
                                              :x))))))
    (ok (equal '(:1-setup :2-setup :body :2-teardown :1-teardown) (log-of)))))

(deftest call-with-fixtures-empty-list
  (ok (eq :ran (call-with-fixtures '() (lambda () :ran)))))

;;; --- FIXTURE-VALUE and the active set --------------------------------

(deftest fixture-value-inside-scope
  (with-fixture (a fix-a)
    (declare (ignore a))
    (ok (eq :a (fixture-value 'fix-a)))))

(deftest fixture-value-after-scope-is-not-active
  (with-fixture (a fix-a)
    (declare (ignore a)))
  (ok (signals (fixture-value 'fix-a) 'fixture-not-active)))

(deftest fixture-not-active-carries-the-name
  (ok (eq 'fix-2
          (handler-case (fixture-value 'fix-2)
            (fixture-not-active (c) (fixture-error-name c))))))

(deftest fixture-not-active-use-value
  (ok (eql 42 (handler-bind ((fixture-not-active
                               (lambda (c) (use-value 42 c))))
                (fixture-value 'fix-2)))))

(deftest fixture-not-active-during-own-setup-and-teardown
  (let ((*log* '()))
    (ok (eq :peeked (with-fixture (p self-peek) p)))
    (ok (equal '((:setup :not-active) (:teardown :not-active)) (log-of)))))

(deftest nested-instances-innermost-wins
  (let ((*log* '()))
    (with-fixture (outer counter)
      (with-fixture (inner counter)
        (ok (/= outer inner) "each WITH-FIXTURE sets up a fresh instance")
        (ok (eql inner (fixture-value 'counter))))
      (ok (eql outer (fixture-value 'counter))
          "the outer instance is active again"))))

;;; --- dependencies ----------------------------------------------------

(deftest dependency-is-set-up-around-the-dependent
  (let ((*log* '()))
    (ok (equal '(:b :a) (with-fixture (b fix-b)
                          (ok (eq :a (fixture-value 'fix-a))
                              "a dependency is active inside the dependent")
                          b)))
    (ok (equal '(:a-setup (:b-setup :a) (:b-teardown :a) :a-teardown) (log-of)))))

(deftest dependency-reuses-active-instance
  (let ((*log* '()))
    (with-fixture (a fix-a)
      (declare (ignore a))
      (with-fixture (b fix-b)
        (ok (equal '(:b :a) b))))
    (ok (equal '(:a-setup (:b-setup :a) (:b-teardown :a) :a-teardown) (log-of))
        "FIX-A is set up once")))

(deftest call-with-fixtures-dependency-reuses-earlier-name
  (let ((*log* '()))
    (call-with-fixtures '(fix-a fix-b) (lambda () nil))
    (ok (= 1 (count :a-setup *log*)))
    (ok (= 1 (count :a-teardown *log*)))))

(deftest dependency-cycle-signals-fixture-error
  (ok (signals (with-fixture (x cycle-a) x) 'fixture-error)))

;;; --- teardown on every exit ------------------------------------------

(deftest teardown-on-error
  (let ((*log* '()))
    (ignore-errors
     (with-fixtures ((one fix-1) (two fix-2))
       (declare (ignore one two))
       (error "boom")))
    (ok (equal '(:1-setup :2-setup :2-teardown :1-teardown) (log-of)))))

(deftest teardown-on-throw
  (let ((*log* '()))
    (catch 'out
      (with-fixture (a fix-a)
        (declare (ignore a))
        (throw 'out nil)))
    (ok (equal '(:a-setup :a-teardown) (log-of)))))

(deftest teardown-on-return-from
  (let ((*log* '()))
    (block out
      (with-fixture (a fix-a)
        (declare (ignore a))
        (return-from out nil)))
    (ok (equal '(:a-setup :a-teardown) (log-of)))))

(deftest failed-setup-tears-down-earlier-fixtures
  (let ((*log* '())
        (body-ran nil))
    (ok (signals (with-fixtures ((one fix-1) (bad broken-setup))
                   (declare (ignore one bad))
                   (setf body-ran t))
                 'error))
    (ng body-ran)
    (ok (equal '(:1-setup :broken-setup :1-teardown) (log-of))
        "the failed fixture never yielded, so its teardown does not run")))

(deftest failed-teardown-still-tears-down-the-rest
  (let ((*log* '()))
    (ok (signals (with-fixtures ((one fix-1) (bt broken-teardown))
                   (declare (ignore one bt)))
                 'error))
    (ok (equal '(:1-setup :1-teardown) (log-of)))))

;;; --- UNDEFINED-FIXTURE ------------------------------------------------

(deftest undefined-fixture-signalled
  (ok (signals (with-fixture (x no-such-fixture) x) 'undefined-fixture))
  (ok (eq 'no-such-fixture
          (handler-case (with-fixture (x no-such-fixture) x)
            (undefined-fixture (c) (fixture-error-name c))))))

(deftest undefined-fixture-use-value
  (let ((*log* '()))
    (ok (eql 1 (handler-bind ((undefined-fixture
                                (lambda (c) (use-value 'fix-1 c))))
                 (with-fixture (x no-such-fixture) x))))
    (ok (equal '(:1-setup :1-teardown) (log-of)))))

(deftest undefined-dependency-signalled
  (ok (signals (with-fixture (x needs-missing) x) 'undefined-fixture)))

(deftest undefined-fixture-in-call-with-fixtures
  (ok (signals (call-with-fixtures '(no-such-fixture) (lambda () nil))
               'undefined-fixture)))

;;; --- macroexpansion-time conditions -----------------------------------

(deftest deffixture-without-yield
  (ok (signals (macroexpand-1 '(deffixture no-yield () (print 1)))
               'fixture-did-not-yield))
  (ok (eq 'no-yield
          (handler-case (macroexpand-1 '(deffixture no-yield () (print 1)))
            (fixture-did-not-yield (c) (fixture-error-name c))))))

(deftest deffixture-yield-twice
  (ok (signals (macroexpand-1 '(deffixture twice () (yield 1) (yield 2)))
               'fixture-yielded-twice))
  (ok (signals (macroexpand-1 '(deffixture twice () (let ((x 1)) (yield x)) (yield 2)))
               'fixture-yielded-twice)))

(deftest deffixture-misplaced-yield
  (ok (signals (macroexpand-1 '(deffixture misplaced () (when t (yield 1))))
               'fixture-definition-error))
  (ok (signals (macroexpand-1 '(deffixture misplaced () (list (yield 1))))
               'fixture-definition-error)))

(deftest deffixture-bad-name-or-dependency
  (ok (signals (macroexpand-1 '(deffixture "name" () (yield 1)))
               'fixture-definition-error))
  (ok (signals (macroexpand-1 '(deffixture good ((not a symbol)) (yield 1)))
               'fixture-definition-error)))

(deftest yield-outside-deffixture
  (ok (signals (macroexpand-1 '(yield 1)) 'fixture-definition-error)))

(deftest use-fixtures-bad-scope
  (ok (signals (macroexpand-1 '(use-fixtures :session fix-a))
               'fixture-definition-error)))

(deftest conditions-are-fixture-errors
  (ok (subtypep 'fixture-error 'error))
  (dolist (type '(fixture-definition-error fixture-did-not-yield fixture-yielded-twice
                  undefined-fixture fixture-not-active))
    (ok (subtypep type 'fixture-error) (string type)))
  (ok (subtypep 'fixture-did-not-yield 'fixture-definition-error))
  (ok (subtypep 'fixture-yielded-twice 'fixture-definition-error)))

;;; --- the system fixture from defs.lisp --------------------------------

(deftest system-fixture-is-active
  (ok (integerp (fixture-value 'sys-fix))
      "USE-SYSTEM-FIXTURES in defs.lisp wraps this run"))
