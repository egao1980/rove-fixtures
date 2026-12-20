;;;; Named fixtures on Rove's exported around hooks (cl-stack#1000).
;;;; Rules: docs/capabilities/testing.md, section "Named fixtures".

(in-package #:rove-fixtures)

;;; --- registry ----------------------------------------------------------

(defstruct (fixture (:constructor make-fixture (name dependencies setup documentation)))
  "A DEFFIXTURE definition. SETUP takes the dependency values and returns
(values VALUE TEARDOWN); TEARDOWN is a function of no arguments."
  (name nil :type symbol :read-only t)
  (dependencies '() :type list :read-only t)
  (setup #'values :type function :read-only t)
  (documentation nil :type (or null string) :read-only t))

(defvar *fixtures* (make-hash-table :test 'eq)
  "Fixture name -> FIXTURE.")

(defun register-fixture (name dependencies setup documentation)
  "Define or replace the fixture NAME. Returns NAME."
  (setf (gethash name *fixtures*)
        (make-fixture name dependencies setup documentation))
  name)

;;; --- body splitter (macroexpansion time) --------------------------------

(defun definition-error (name reason &optional (type 'fixture-definition-error))
  (error type :name (and (symbolp name) name) :reason reason))

(defun yield-form-p (form)
  (and (consp form) (eq (car form) 'yield)))

(defun declaration-form-p (form)
  (and (consp form) (eq (car form) 'declare)))

(defun count-yields (form)
  "Number of (YIELD ...) forms in the tree FORM. Quoted data is skipped;
macros that expand into YIELD are not seen."
  (cond ((atom form) 0)
        ((eq (car form) 'quote) 0)
        (t (+ (if (eq (car form) 'yield) 1 0)
              (loop for tail = form then (cdr tail)
                    while (consp tail)
                    sum (count-yields (car tail)))))))

(defun variable-symbol-p (x)
  (and (symbolp x) (not (constantp x))))

(defun check-fixture-name (name)
  (unless (and name (symbolp name))
    (definition-error name (format nil "the name ~S is not a symbol" name))))

(defun check-dependencies (name dependencies)
  (unless (and (listp dependencies)
               (null (cdr (last dependencies)))
               (every #'variable-symbol-p dependencies))
    (definition-error name (format nil "the dependencies ~S are not a list of fixture names"
                                   dependencies)))
  (loop for (dependency . rest) on dependencies
        when (member dependency rest)
          do (definition-error name (format nil "the dependency ~S is listed twice"
                                            dependency))))

(defun parse-fixture-body (body)
  "Split BODY into (values FORMS DECLARATIONS DOCSTRING). A leading string is the
docstring only when more forms follow it."
  (let ((doc nil) (declarations '()))
    (loop
      (let ((form (first body)))
        (cond ((and (stringp form) (null doc) (rest body))
               (setf doc form))
              ((declaration-form-p form)
               (push form declarations))
              (t (return (values body (nreverse declarations) doc)))))
      (setf body (rest body)))))

(defun split-declarations (body)
  "Split BODY into (values DECLARATIONS FORMS)."
  (let ((position (position-if-not #'declaration-form-p body)))
    (if position
        (values (subseq body 0 position) (nthcdr position body))
        (values body '()))))

(defun misplaced-yield (name form)
  (definition-error name (format nil "YIELD may only be nested in LET, LET*, PROGN or ~
                                      LOCALLY, not in ~S" form)))

(defun split-forms (name forms)
  "FORMS hold exactly one YIELD. Return one form that runs the setup part and returns
(values VALUE TEARDOWN): TEARDOWN is a closure running every form after the YIELD,
level by level, each in its own lexical scope. Each outer level runs in the
UNWIND-PROTECT cleanup of the level inside it, so an error in one level still runs
the outer ones."
  (let ((position (position-if #'plusp forms :key #'count-yields)))
    (unless position
      (misplaced-yield name forms))
    (let ((before (subseq forms 0 position))
          (form (nth position forms))
          (after (nthcdr (1+ position) forms)))
      `(progn
         ,@before
         ,(cond ((yield-form-p form)
                 (unless (and (listp (cdr form))
                              (null (cddr form))
                              (zerop (count-yields (cdr form))))
                   (definition-error name (format nil "malformed ~S" form)))
                 `(values ,(second form) (lambda () ,@after)))
                ((null after) (split-form name form))
                (t (let ((value (gensym "VALUE")) (teardown (gensym "TEARDOWN")))
                     `(multiple-value-bind (,value ,teardown) ,(split-form name form)
                        (values ,value (lambda ()
                                         (unwind-protect (funcall ,teardown)
                                           ,@after)))))))))))

(defun split-form (name form)
  "FORM holds the YIELD but is not the YIELD itself."
  (case (car form)
    ((let let*)
     (unless (and (consp (cdr form)) (listp (cadr form)))
       (misplaced-yield name form))
     (destructuring-bind (operator bindings &rest body) form
       (when (plusp (count-yields bindings))
         (misplaced-yield name form))
       (multiple-value-bind (declarations forms) (split-declarations body)
         `(,operator ,bindings ,@declarations ,(split-forms name forms)))))
    (locally
      (multiple-value-bind (declarations forms) (split-declarations (rest form))
        `(locally ,@declarations ,(split-forms name forms))))
    (progn (split-forms name (rest form)))
    (t (misplaced-yield name form))))

(defmacro yield (&optional value)
  "Only valid inside a DEFFIXTURE body: hands VALUE to the code the fixture wraps.
The forms before it are setup, the forms after it teardown. Anywhere else it signals
FIXTURE-DEFINITION-ERROR at macroexpansion time."
  (declare (ignore value))
  (error 'fixture-definition-error :reason "YIELD outside DEFFIXTURE"))

(defmacro deffixture (name dependencies &body body)
  "Define or replace the fixture NAME; return NAME. DEPENDENCIES are fixture names;
the variable of each name holds that fixture's value in setup and teardown. BODY,
after an optional docstring and declarations, calls (YIELD [value]) exactly once, as
a top-level form or nested only in LET, LET*, PROGN or LOCALLY. Forms before it are
setup; forms after it are teardown, run under UNWIND-PROTECT."
  (check-fixture-name name)
  (check-dependencies name dependencies)
  (multiple-value-bind (forms declarations doc) (parse-fixture-body body)
    (let ((count (count-yields forms)))
      (cond ((zerop count) (definition-error name nil 'fixture-did-not-yield))
            ((> count 1) (definition-error name nil 'fixture-yielded-twice))))
    `(register-fixture ',name ',dependencies
                       (lambda (,@dependencies)
                         (declare (ignorable ,@dependencies))
                         ,@declarations
                         ,(split-forms name forms))
                       ,doc)))

;;; --- runtime -------------------------------------------------------------

(defvar *active* '()
  "Alist (name . value) of the active instances, innermost first. Only rebound.")

(defvar *in-setup* '()
  "Names whose setup, dependencies included, is running: the cycle check.")

(defun find-fixture (name)
  "The FIXTURE named NAME. Signals UNDEFINED-FIXTURE with the restart USE-VALUE
(a fixture name to set up instead, checked again)."
  (loop
    (let ((fixture (and (symbolp name) (gethash name *fixtures*))))
      (when fixture
        (return fixture))
      (restart-case (error 'undefined-fixture :name name)
        (use-value (other)
          :report "Set up another fixture instead."
          :interactive (lambda ()
                         (format *query-io* "Fixture name: ")
                         (force-output *query-io*)
                         (list (read *query-io*)))
          (setf name other))))))

(defun call-with-instance (name function)
  "Set up a fresh instance of NAME, call FUNCTION with its value while the instance
is active, tear it down on any exit. Returns FUNCTION's values."
  (let* ((fixture (find-fixture name))
         (name (fixture-name fixture))
         (outer *in-setup*))
    (when (member name outer)
      (error 'fixture-error :name name))
    (let ((*in-setup* (cons name outer)))
      (call-with-fixture-values
       (fixture-dependencies fixture) t
       (lambda (&rest dependency-values)
         (multiple-value-bind (value teardown)
             (apply (fixture-setup fixture) dependency-values)
           (let ((*in-setup* outer))
             (unwind-protect
                  (let ((*active* (acons name value *active*)))
                    (funcall function value))
               (funcall teardown)))))))))

(defun call-with-fixture-values (names reuse function)
  "Set up NAMES left to right, each inside the previous one, and apply FUNCTION to
their values. With REUSE (dependencies), take the innermost active instance of a
name when there is one."
  (labels ((next (names values)
             (if (endp names)
                 (apply function (reverse values))
                 (let ((entry (and reuse (assoc (first names) *active*))))
                   (if entry
                       (next (rest names) (cons (cdr entry) values))
                       (call-with-instance (first names)
                                           (lambda (value)
                                             (next (rest names) (cons value values)))))))))
    (next names '())))

(defun call-with-fixtures (names thunk)
  "Set up fresh instances of the fixtures in the list NAMES, left to right, call THUNK
with no arguments inside them, tear them down right to left. Returns THUNK's values."
  (check-type names list)
  (call-with-fixture-values names nil
                            (lambda (&rest values)
                              (declare (ignore values))
                              (funcall thunk))))

(defmacro with-fixture ((var name) &body body)
  "Set up a fresh instance of the fixture NAME, bind VAR to its value, run BODY
(which may start with declarations), tear down. Returns BODY's values."
  `(with-fixtures ((,var ,name)) ,@body))

(defmacro with-fixtures ((&rest bindings) &body body)
  "Each binding is (VAR NAME). Set up fresh instances left to right (like LET*), bind
the VARs, run BODY (which may start with declarations), tear down right to left.
Returns BODY's values."
  (dolist (binding bindings)
    (unless (and (consp binding) (consp (cdr binding)) (null (cddr binding))
                 (variable-symbol-p (first binding))
                 (second binding) (symbolp (second binding)))
      (definition-error nil (format nil "the binding ~S is not (VAR NAME)" binding))))
  (let ((temps (loop repeat (length bindings) collect (gensym "VALUE"))))
    `(call-with-fixture-values ',(mapcar #'second bindings) nil
                               (lambda (,@temps)
                                 ;; ECL warns on a temp whose VAR the body ignores.
                                 (declare (ignorable ,@temps))
                                 (let* ,(mapcar (lambda (binding temp) (list (first binding) temp))
                                                bindings temps)
                                   ,@body)))))

(defun fixture-value (name)
  "The value of the innermost active instance of the fixture NAME. Signals
FIXTURE-NOT-ACTIVE with the restart USE-VALUE (the value to return)."
  (let ((entry (assoc name *active*)))
    (if entry
        (cdr entry)
        (restart-case (error 'fixture-not-active :name name)
          (use-value (value)
            :report "Return a value instead."
            :interactive (lambda ()
                           (format *query-io* "Value (evaluated): ")
                           (force-output *query-io*)
                           (list (eval (read *query-io*))))
            value)))))

(defmacro use-fixtures (scope &rest names)
  "Wrap the current package's tests in CALL-WITH-FIXTURES of NAMES (not evaluated).
SCOPE :EACH defines the package's ROVE:EACH-AROUND (a fresh instance per test),
:SUITE its ROVE:SUITE-AROUND (one per package run). Replaces an earlier hook of
that scope."
  (let ((run (gensym "RUN")))
    (case scope
      (:each `(rove:each-around (,run) (call-with-fixtures ',names ,run)))
      (:suite `(rove:suite-around (,run) (call-with-fixtures ',names ,run)))
      (t (definition-error nil (format nil "the scope ~S is not :EACH or :SUITE" scope))))))

(defmacro use-system-fixtures (system &rest names)
  "Define ROVE:SYSTEM-AROUND for SYSTEM: one instance of each of NAMES (not evaluated)
around the system's test run. The form must sit in a file of that system."
  (let ((run (gensym "RUN")))
    `(rove:system-around ,system (,run) (call-with-fixtures ',names ,run))))
