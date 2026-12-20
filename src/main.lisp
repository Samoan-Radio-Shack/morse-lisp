;;;; The program's entry point: sets up the console, runs the command line,
;;;; prints what it says, plays the tones, and exits.

(in-package :morse)

(defun main ()
  #+win32 (ignore-errors
           (sb-alien:alien-funcall
            (sb-alien:extern-alien "SetConsoleOutputCP" (function sb-alien:int sb-alien:unsigned-int)) 65001))
  ;; UTF-8 whatever the system's own encoding is, so the frame prints the same everywhere. On
  ;; Windows, SBCL's own streams write Unicode to the console already, and there are no file
  ;; descriptors to make new ones from.
  (let ((out #+win32 *standard-output*
             #-win32 (sb-sys:make-fd-stream 1 :output t :external-format :utf-8 :buffering :full))
        (err #+win32 *error-output*
             #-win32 (sb-sys:make-fd-stream 2 :output t :external-format :utf-8 :buffering :line)))
    (multiple-value-bind (code text errors to-play) (run (rest sb-ext:*posix-argv*))
      (write-string errors err)
      (finish-output err)
      (write-string text out)
      (finish-output out)
      (when to-play
        (play to-play (lambda (warning) (format err "~A~%" warning) (finish-output err)))
        (format out "♪ Done.~%")
        (finish-output out))
      (sb-ext:exit :code code :abort t))))
