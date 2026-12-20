;;;; morse: converts text to Morse code and back, and can play it as tones.
;;;; A command-line port of https://github.com/Samoan-Radio-Shack/morse.

(defsystem "morse"
  :version "1.0.0"
  :author "Tauasa Timoteo"
  :license "MIT"
  :description "Converts text to Morse code and back, and plays it as tones"
  :pathname "src/"
  :serial t
  :components ((:file "package")
               (:file "converter")
               (:file "player")
               (:file "cli")
               (:file "main"))
  :in-order-to ((test-op (test-op "morse/tests"))))

(defsystem "morse/tests"
  :depends-on ("morse")
  :pathname "tests/"
  :components ((:file "tests"))
  :perform (test-op (o c) (uiop:symbol-call :morse-tests :run-tests)))
