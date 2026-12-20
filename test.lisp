;;;; Runs the tests and exits 1 if any fails: sbcl --non-interactive --load test.lisp
(require :asdf)
(asdf:load-asd (merge-pathnames "morse.asd" *load-truename*))
(asdf:load-system "morse/tests")
(sb-ext:exit :code (if (uiop:symbol-call :morse-tests :run-tests) 0 1))
