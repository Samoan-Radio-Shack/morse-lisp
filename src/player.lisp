;;;; Plays Morse code as a 700 Hz tone at about 20 words a minute. It writes
;;;; the tones to a temporary WAV file and plays it with the system's own
;;;; player: afplay on macOS, PowerShell's SoundPlayer on Windows, and the
;;;; first of paplay, pw-play, aplay, play or ffplay found on Linux and other
;;;; systems. A port of org.tauasa.apps.morse.MorsePlayer.

(in-package :morse)

(defconstant +sample-rate+ 44100)
(defconstant +dot-ms+ 60)
(defconstant +ramp-ms+ 10)

(defun samples (ms) (floor (* +sample-rate+ ms) 1000))

(defun write-little (value size out)
  (dotimes (i size) (vector-push-extend (ldb (byte 8 (* 8 i)) value) out)))

(defun tone (ms out)
  (let ((total (samples ms))
        (ramp (samples +ramp-ms+)))
    (dotimes (i total)
      (let* ((envelope (cond ((< i ramp) (/ i ramp))
                             ((> i (- total ramp)) (/ (- total i) ramp))
                             (t 1)))
             (value (* 0.5d0 envelope (sin (/ (* 2 pi 700 i) +sample-rate+)))))
        (write-little (ldb (byte 16 0) (truncate (* value 32767))) 2 out)))))

(defun silence (ms out)
  (dotimes (i (* 2 (samples ms))) (vector-push-extend 0 out)))

(defun pcm (morse)
  "The 16-bit mono little-endian samples at 44.1 kHz for a Morse string."
  (let ((out (make-array 0 :element-type '(unsigned-byte 8) :adjustable t :fill-pointer 0)))
    (loop for word in (split-on " / " morse)
          for w from 0
          do (when (plusp w) (silence (* 7 +dot-ms+) out))
             (loop for letter in (split-on " " (trim word))
                   for l from 0
                   do (when (plusp l) (silence (* 3 +dot-ms+) out))
                      (loop for symbol across letter
                            for s from 0
                            do (when (plusp s) (silence +dot-ms+ out))
                               (case symbol
                                 (#\. (tone +dot-ms+ out))
                                 (#\- (tone (* 3 +dot-ms+) out))))))
    out))

(defun wav-data (morse)
  "A whole WAV file, header and 16-bit mono samples at 44.1 kHz, for a Morse string."
  (let* ((pcm (pcm morse))
         (size (length pcm))
         (out (make-array (+ 44 size) :element-type '(unsigned-byte 8) :adjustable t :fill-pointer 0)))
    (flet ((ascii (string) (loop for ch across string do (vector-push-extend (char-code ch) out))))
      (ascii "RIFF") (write-little (+ 36 size) 4 out) (ascii "WAVEfmt ")
      (write-little 16 4 out) (write-little 1 2 out) (write-little 1 2 out)
      (write-little +sample-rate+ 4 out) (write-little (* 2 +sample-rate+) 4 out)
      (write-little 2 2 out) (write-little 16 2 out)
      (ascii "data") (write-little size 4 out))
    (loop for byte across pcm do (vector-push-extend byte out))
    (coerce out '(simple-array (unsigned-byte 8) (*)))))

(defun player-command (path platform exists)
  "The program and arguments that play a WAV file, as a list, or NIL when
there's none. PLATFORM is :darwin, :windows or anything else; EXISTS says
whether a program is on the PATH."
  (case platform
    (:darwin (list "afplay" path))
    (:windows (list "powershell" "-NoProfile" "-NonInteractive" "-Command"
                    (format nil "(New-Object System.Media.SoundPlayer '~A').PlaySync()"
                            (join "''" (split-on "'" path)))))
    (t (cond ((funcall exists "paplay") (list "paplay" path))
             ((funcall exists "pw-play") (list "pw-play" path))
             ((funcall exists "aplay") (list "aplay" "-q" path))
             ((funcall exists "play") (list "play" "-q" path))
             ((funcall exists "ffplay") (list "ffplay" "-nodisp" "-autoexit" "-loglevel" "quiet" path))))))

(defun on-path-p (program)
  (loop for dir in (split-on #+win32 ";" #-win32 ":" (or (uiop:getenv "PATH") ""))
        thereis (and (plusp (length dir))
                     (probe-file (merge-pathnames program (uiop:ensure-directory-pathname dir))))))

(defun platform ()
  #+darwin :darwin #+win32 :windows #-(or darwin win32) :other)

(defun play (morse warn)
  "Plays a Morse string and waits until it ends. Returns NIL, after calling
WARN with a warning, when there's no player or it fails."
  (uiop:with-temporary-file (:stream stream :pathname path :type "wav" :element-type '(unsigned-byte 8))
    (write-sequence (wav-data morse) stream)
    (finish-output stream)
    (close stream)
    (let ((command (player-command (uiop:native-namestring path) (platform) #'on-path-p)))
      (cond ((null command)
             (funcall warn "Warning: No audio player found (tried paplay, pw-play, aplay, play and ffplay). --play will be skipped.")
             nil)
            ((eql 0 (ignore-errors (nth-value 2 (uiop:run-program command :ignore-error-status t)))) t)
            (t
             (funcall warn (format nil "Warning: Audio unavailable (~A didn't play the tones). --play will be skipped."
                                   (first command)))
             nil)))))
