;;;; Builds the morse executable: sbcl --non-interactive --load build.lisp
(require :asdf)
(asdf:load-asd (merge-pathnames "morse.asd" *load-truename*))
(asdf:load-system "morse")
(sb-ext:save-lisp-and-die #+win32 "morse.exe" #-win32 "morse"
                          :toplevel #'morse:main :executable t :save-runtime-options t)
