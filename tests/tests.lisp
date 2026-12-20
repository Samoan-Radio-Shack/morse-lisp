;;;; The tests: the Java version's MorseConverterTest cases and more, the
;;;; WAV's format and timing, which player each system gets, and the command
;;;; line's output, errors and exit codes. None plays sound.

(defpackage :morse-tests
  (:use :cl)
  (:export #:run-tests))

(in-package :morse-tests)

(defvar *run* 0)
(defvar *failed* 0)

(defun check (name ok &optional got expected)
  (incf *run*)
  (unless ok
    (incf *failed*)
    (format t "not ok ~D - ~A~%" *run* name)
    (when (or got expected) (format t "#   got:      ~S~%#   expected: ~S~%" got expected))))

(defun same (name got expected) (check name (equal got expected) got expected))

(defun error-of (function input)
  (handler-case (progn (funcall function input) nil)
    (morse:morse-error (e) (morse:morse-error-message e))))

(defun converter-tests ()
  (same "a single letter" (morse:encode "A") ".-")
  (same "a word" (morse:encode "SOS") "... --- ...")
  (same "words are split by \" / \"" (morse:encode "HI THERE") ".... .. / - .... . .-. .")
  (same "lower case is the same as upper" (morse:encode "a") ".-")
  (same "digits" (morse:encode "123") ".---- ..--- ...--")
  (same "punctuation" (morse:encode ".") ".-.-.-")
  (same "an unsupported character is refused, naming where it is" (error-of #'morse:encode "Hello #World")
        "Unsupported character: '#' (position 1 in word \"#WORLD\").")
  (same "blank text is refused" (error-of #'morse:encode "   ") "Input text must not be empty.")
  (same "a single code" (morse:decode ".-") "A")
  (same "a word in Morse" (morse:decode "... --- ...") "SOS")
  (same "words in Morse" (morse:decode ".... .. / - .... . .-. .") "HI THERE")
  (same "digits in Morse" (morse:decode ".---- ..--- ...--") "123")
  (same "an unknown code is refused" (error-of #'morse:decode "..---.") "Unknown Morse sequence: '..---.'.")
  (same "empty Morse is refused" (error-of #'morse:decode "") "Input Morse code must not be empty.")
  (same "a round trip" (morse:decode (morse:encode "HELLO WORLD")) "HELLO WORLD")
  (same "a round trip with digits" (morse:decode (morse:encode "MEETING AT 3PM")) "MEETING AT 3PM")
  (same "any whitespace between words is one break"
        (morse:encode (format nil "  two~C~% words  " #\Tab)) "- .-- --- / .-- --- .-. -.. ...")
  (same "extra spaces in Morse are ignored" (morse:decode "  ...   ---   ...  /  ..  ") "SOS I")
  (same "a letter outside the table is named" (error-of #'morse:encode "ñ")
        "Unsupported character: 'Ñ' (position 1 in word \"Ñ\").")
  (let ((map (morse:encode-map)))
    (same "all 45 characters have a code" (length map) 45)
    (same "no two characters share a code" (length (remove-duplicates (mapcar #'cdr map) :test #'string=)) 45)
    (loop for (ch . code) in map
          do (same (format nil "~C round-trips" ch) (morse:decode code) (string ch)))))

;; 44.1 kHz, 16-bit mono: 2 bytes a sample.
(defun bytes-for (ms) (* 2 (floor (* 44100 ms) 1000)))

(defun little (wav offset size)
  (loop for i below size sum (ash (aref wav (+ offset i)) (* 8 i))))

(defun ascii (wav offset size) (map 'string #'code-char (subseq wav offset (+ offset size))))

(defun data-length (wav)
  (same "a RIFF WAVE file" (list (ascii wav 0 4) (ascii wav 8 8)) '("RIFF" "WAVEfmt "))
  (same "16-bit mono PCM at 44.1 kHz"
        (mapcar (lambda (field) (apply #'little wav field)) '((16 4) (20 2) (22 2) (24 4) (28 4) (32 2) (34 2)))
        '(16 1 1 44100 88200 2 16))
  (same "then the samples" (ascii wav 36 4) "data")
  (let ((size (little wav 40 4)))
    (same "the data chunk says how long it is" (length wav) (+ 44 size))
    (same "and so does the RIFF header" (little wav 4 4) (+ 36 size))
    size))

(defun player-tests ()
  (same "a dot is 60 ms" (data-length (morse:wav-data ".")) (bytes-for 60))
  (same "a dash is 180 ms" (data-length (morse:wav-data "-")) (bytes-for 180))
  (same "symbols in a letter are 60 ms apart" (data-length (morse:wav-data "..")) (* 3 (bytes-for 60)))
  (same "letters are 180 ms apart" (data-length (morse:wav-data ". .")) (+ (* 2 (bytes-for 60)) (bytes-for 180)))
  (same "words are 420 ms apart" (data-length (morse:wav-data ". / .")) (+ (* 2 (bytes-for 60)) (bytes-for 420)))
  (let* ((dot (subseq (morse:wav-data ".") 44))
         (samples (loop for i below (floor (length dot) 2)
                        collect (let ((u (little dot (* 2 i) 2))) (if (>= u 32768) (- u 65536) u))))
         (peak (reduce #'max (mapcar #'abs samples))))
    (same "a tone starts silent, so it does not click" (first samples) 0)
    (check "and peaks at about half of full scale" (< 16000 peak 16385) peak '(16001 16384)))
  (check "a gap is silent"
         (every #'zerop (subseq (morse:wav-data ". .") (+ 44 (bytes-for 60)) (+ 44 (bytes-for 60) (bytes-for 180)))))
  (same "macOS plays with afplay" (morse:player-command "x.wav" :darwin (constantly nil)) '("afplay" "x.wav"))
  (same "Windows plays with PowerShell, the path quoted"
        (morse:player-command "C:\\it's.wav" :windows (constantly nil))
        '("powershell" "-NoProfile" "-NonInteractive" "-Command"
          "(New-Object System.Media.SoundPlayer 'C:\\it''s.wav').PlaySync()"))
  (same "Linux plays with the first player it finds"
        (morse:player-command "x.wav" :linux (lambda (p) (member p '("aplay" "ffplay") :test #'string=)))
        '("aplay" "-q" "x.wav"))
  (same "and with none, there is no command" (morse:player-command "x.wav" :linux (constantly nil)) nil))

(defun lines (&rest lines) (format nil "~{~A~%~}" lines))

(defun command-tests ()
  (same "encode prints the Java version's frame, the words joined"
        (multiple-value-list (morse:run '("encode" "Hello" "World")))
        (list 0 (lines "┌─ Input (Text) ────────────────────────────────────────"
                       "│  Hello World"
                       "├─ Output (Morse) ──────────────────────────────────────"
                       "│  .... . .-.. .-.. --- / .-- --- .-. .-.. -.."
                       "└────────────────────────────────────────────────────────")
              "" nil))
  (same "decode is not case-sensitive, and --play plays the input as typed"
        (multiple-value-list (morse:run '("DECODE" "-- --- .-. ... ." "--play")))
        (list 0 (lines "┌─ Input (Morse) ───────────────────────────────────────"
                       "│  -- --- .-. ... ."
                       "├─ Output (Text) ───────────────────────────────────────"
                       "│  MORSE"
                       "└────────────────────────────────────────────────────────"
                       ""
                       "♪ Playing Morse tones...")
              "" "-- --- .-. ... ."))
  (same "encode plays the Morse" (nth-value 3 (morse:run '("encode" "--play" "sos"))) "... --- ...")
  (loop for (args message) in '((("decode" "..---.") "Unknown Morse sequence: '..---.'.")
                                (("encode" "ab#") "Unsupported character: '#' (position 3 in word \"AB#\").")
                                (("translate" "x") "Unknown command: 'translate'. Expected 'encode' or 'decode'.")
                                (("gui") "morse-lisp has no GUI. Use 'encode' or 'decode'.")
                                (("encode" "--play") "No input provided."))
        do (same (format nil "~{~A~^ ~} fails, printing only the error" args)
                 (multiple-value-list (morse:run args))
                 (list 1 "" (format nil "ERROR: ~A~%" message) nil)))
  (same "no command fails, pointing at --help" (multiple-value-list (morse:run '()))
        (list 1 (lines "Run with --help for usage information.") (lines "ERROR: No command specified.") nil))
  (dolist (args '(("--help") ("-h") ("encode" "--help" "x")))
    (multiple-value-bind (code out) (morse:run args)
      (check (format nil "~{~A~^ ~} prints the help" args)
             (and (zerop code) (search (lines "USAGE:" "  morse <command> [options] <input>") out))))))

(defun run-tests ()
  (setf *run* 0 *failed* 0)
  (converter-tests)
  (player-tests)
  (command-tests)
  (format t "~D tests, ~D failed~%" *run* *failed*)
  (zerop *failed*))
