;;;; Converts text to Morse code and back. Letters are separated by one space,
;;;; words by " / ". A port of org.tauasa.apps.morse.MorseConverter.

(in-package :morse)

(define-condition morse-error (error)
  ((message :initarg :message :reader morse-error-message))
  (:report (lambda (condition stream) (write-string (morse-error-message condition) stream)))
  (:documentation "Input that can't be encoded or decoded. The message is what the user sees."))

(defparameter *table*
  '(;; Letters
    (#\A . ".-")    (#\B . "-...")  (#\C . "-.-.")  (#\D . "-..")
    (#\E . ".")     (#\F . "..-.")  (#\G . "--.")   (#\H . "....")
    (#\I . "..")    (#\J . ".---")  (#\K . "-.-")   (#\L . ".-..")
    (#\M . "--")    (#\N . "-.")    (#\O . "---")   (#\P . ".--.")
    (#\Q . "--.-")  (#\R . ".-.")   (#\S . "...")   (#\T . "-")
    (#\U . "..-")   (#\V . "...-")  (#\W . ".--")   (#\X . "-..-")
    (#\Y . "-.--")  (#\Z . "--..")
    ;; Digits
    (#\0 . "-----") (#\1 . ".----") (#\2 . "..---") (#\3 . "...--")
    (#\4 . "....-") (#\5 . ".....") (#\6 . "-....") (#\7 . "--...")
    (#\8 . "---..") (#\9 . "----.")
    ;; Punctuation
    (#\. . ".-.-.-") (#\, . "--..--") (#\? . "..--..")
    (#\! . "-.-.--") (#\- . "-....-") (#\/ . "-..-.")
    (#\@ . ".--.-.") (#\( . "-.--.")  (#\) . "-.--.-")))

(defun encode-map ()
  "A copy of the table, character to code, as an alist."
  (copy-alist *table*))

(defparameter +whitespace+ '(#\Space #\Tab #\Newline #\Return #\Page #.(code-char 11)))

(defun whitespacep (ch) (member ch +whitespace+))

(defun trim (string) (string-trim +whitespace+ string))

(defun blankp (string) (every #'whitespacep string))

(defun refuse (message) (error 'morse-error :message message))

(defun split-on (separator string)
  "The parts of STRING between each occurrence of SEPARATOR."
  (loop with size = (length separator)
        for start = 0 then (+ found size)
        for found = (search separator string :start2 start)
        collect (subseq string start found)
        while found))

(defun split-words (string)
  "The non-empty parts of STRING between runs of whitespace."
  (loop with length = (length string)
        for start = (position-if-not #'whitespacep string) then (position-if-not #'whitespacep string :start end)
        while start
        for end = (or (position-if #'whitespacep string :start start) length)
        collect (subseq string start end)))

(defun join (separator parts)
  (with-output-to-string (out)
    (loop for (part . more) on parts
          do (write-string part out)
             (when more (write-string separator out)))))

(defun encode (text)
  "Encodes plain text. Case doesn't matter, and any run of whitespace is one
word break. Signals MORSE-ERROR for blank text or a character with no code."
  (when (blankp text) (refuse "Input text must not be empty."))
  (join " / "
        (loop for word in (split-words (string-upcase (trim text)))
              collect (join " "
                            (loop for ch across word
                                  for position from 1
                                  collect (or (cdr (assoc ch *table*))
                                              (refuse (format nil "Unsupported character: '~C' (position ~D in word \"~A\")."
                                                              ch position word))))))))

(defun squeeze-spaces (string)
  "STRING with any run of two or more spaces as one."
  (with-output-to-string (out)
    (loop for previous = nil then ch
          for ch across string
          unless (and (char= ch #\Space) (eql previous #\Space))
            do (write-char ch out))))

(defun decode (morse)
  "Decodes Morse code: '.' and '-', one space between letters, \" / \" between
words. Signals MORSE-ERROR for blank input or a sequence with no character."
  (when (blankp morse) (refuse "Input Morse code must not be empty."))
  (join " "
        (loop for word in (split-on " / " (squeeze-spaces (trim morse)))
              collect (coerce (loop for code in (split-on " " (trim word))
                                    unless (string= code "")
                                      collect (or (car (rassoc code *table* :test #'string=))
                                                  (refuse (format nil "Unknown Morse sequence: '~A'." code))))
                              'string))))
