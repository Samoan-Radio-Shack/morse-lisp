;;;; The command line: what to print, where, and what to play, for a list of
;;;; arguments. MAIN does the printing and the playing.

(in-package :morse)

(defconstant +width+ 56)

(defparameter *help*
  (format nil "~{~A~%~}"
          '("╔══════════════════════════════════════════════════╗"
            "║           Morse Code Converter v1.0.0            ║"
            "╚══════════════════════════════════════════════════╝"
            ""
            "USAGE:"
            "  morse <command> [options] <input>"
            ""
            "COMMANDS:"
            "  encode    Convert plain text to Morse code"
            "  decode    Convert Morse code to plain text"
            ""
            "OPTIONS:"
            "  --play    Play audio tones while printing output"
            "  --help    Show this help message"
            ""
            "MORSE FORMAT:"
            "  . = dot      - = dash"
            "  (space)  = letter separator"
            "  /        = word separator"
            ""
            "EXAMPLES:"
            "  morse encode \"Hello World\""
            "  morse encode --play \"SOS\""
            "  morse decode \"... --- ...\""
            "  morse decode --play \".... . .-.. .-.. --- / .-- --- .-. .-.. -..\""
            ""
            "SUPPORTED CHARACTERS:"
            "  A-Z, 0-9, and punctuation: . , ? ! - / @ ( )")))

(defun rule (heading)
  "A heading line, filled with rules to the Java version's width."
  (format nil "~A~A~%" heading (make-string (- +width+ (length heading)) :initial-element #\BOX_DRAWINGS_LIGHT_HORIZONTAL)))

(defun failure (message)
  (values 1 "" (format nil "ERROR: ~A~%" message) nil))

(defun run (args)
  "What to do for these arguments, the program's name left out: the exit
code, what to print on standard output and on standard error, and the Morse
code to play once standard output is printed, after which MAIN prints
\"♪ Done.\"."
  (let* ((first-arg (first args))
         (rest-args (rest args))
         (command (and first-arg (string-downcase first-arg))))
    (cond
      ((null args)
       (values 1 (format nil "Run with --help for usage information.~%") (format nil "ERROR: No command specified.~%") nil))
      ((member first-arg '("--help" "-h") :test #'string=) (values 0 *help* "" nil))
      ((string= command "gui") (failure "morse-lisp has no GUI. Use 'encode' or 'decode'."))
      ((not (member command '("encode" "decode") :test #'string=))
       (failure (format nil "Unknown command: '~A'. Expected 'encode' or 'decode'." first-arg)))
      ((member "--help" rest-args :test #'string=) (values 0 *help* "" nil))
      (t
       (let ((encoding (string= command "encode"))
             (wants-play (member "--play" rest-args :test #'string=))
             (input (trim (join " " (remove "--play" rest-args :test #'string=)))))
         (if (string= input "")
             (failure "No input provided.")
             (handler-case
                 (let* ((output (if encoding (encode input) (decode input)))
                        (frame (concatenate 'string
                                            (rule (format nil "┌─ Input (~A) " (if encoding "Text" "Morse")))
                                            (format nil "│  ~A~%" input)
                                            (rule (format nil "├─ Output (~A) " (if encoding "Morse" "Text")))
                                            (format nil "│  ~A~%" output)
                                            (format nil "└~A~%" (make-string +width+ :initial-element #\BOX_DRAWINGS_LIGHT_HORIZONTAL)))))
                   (if wants-play
                       (values 0 (format nil "~A~%♪ Playing Morse tones...~%" frame) "" (if encoding output input))
                       (values 0 frame "" nil)))
               (morse-error (e) (failure (morse-error-message e))))))))))
