;;; forthlet-inferior-test.el --- ERT tests that drive a real forthlet  -*- lexical-binding: t -*-

;; Run: emacs --batch -l input/forthlet-inferior-test.el
;; (FORTHLET=path picks the binary; the default is this checkout's
;; forth/target/release/forthlet.)

(require 'ert)
(add-to-list 'load-path (file-name-directory (or load-file-name buffer-file-name)))
(when (getenv "FORTHLET") (setq forthlet-program (getenv "FORTHLET")))
(require 'forthlet-inferior)
(when (getenv "FORTHLET") (setq forthlet-program (getenv "FORTHLET")))

(defconst forthlet-test-power
  (concat
   "# Power, the first 2D definition.\n"
   "\n"
   "                                        ╭\n"
   "                                        ┊ 1 ⟶\n"
   "     ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵   ┊ loop e times     iff e is positive\n"
   "                                        ┊    n ❪×❫⟶\n"
   "                                        ╰\n"
   "\n"
   "     ▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧\n"
   "\n"
   "     ▪ Twice! ⎛nameːname  fːverb⎠ ───‣ ⎛code⎠ ⟵\n"
   "          ⌜ ▪ {name} ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ {f} {f} ⟧\n"
   "                                                          ⌟\n")
  "Two definitions on rails and on one row, and a macro whose body follows.")

(defun forthlet-test--wait-for (re &optional seconds)
  "Wait until the process buffer, after the last mark, matches RE."
  (let ((deadline (+ (float-time) (or seconds 10))) found)
    (while (and (not found) (< (float-time) deadline))
      (accept-process-output (forthlet-inferior-process) 0.1)
      (with-current-buffer forthlet-buffer-name
        (save-excursion
          (goto-char (or (get-register ?f) (point-min)))
          (setq found (re-search-forward re nil t)))))
    found))

(defun forthlet-test--mark ()
  "Remember the end of the process buffer: later waits look past it."
  (with-current-buffer (forthlet-run)
    (set-register ?f (point-max))))

(defun forthlet-test--forth (line)
  "Type LINE at the forthlet prompt."
  (forthlet-test--mark)
  (comint-send-string (forthlet-inferior-process) (concat line "\n")))

(defmacro forthlet-test--in-flt (text &rest body)
  "Run BODY in a .flt buffer holding TEXT."
  (declare (indent 1))
  `(with-temp-buffer
     (insert ,text)
     (forthlet-glyphs-flt-mode)
     (goto-char (point-min))
     ,@body))

(defun forthlet-test--line-of (re)
  "Move to the beginning of the line matching RE."
  (goto-char (point-min))
  (re-search-forward re)
  (beginning-of-line))

;;;; Finding the definition at point (no process)

(ert-deftest forthlet-bounds-rails ()
  (forthlet-test--in-flt forthlet-test-power
    (dolist (re '("^ +╭" "1 ⟶" "▪ Power" "❪×❫" "^ +╰$"))
      (forthlet-test--line-of re)
      (let ((b (forthlet-definition-bounds)))
        (should (string-prefix-p "                                        ╭"
                                 (buffer-substring (car b) (cdr b))))
        (should (string-suffix-p "╰" (buffer-substring (car b) (cdr b))))
        (should (= 5 (count-lines (car b) (cdr b))))))))

(ert-deftest forthlet-bounds-one-row ()
  (forthlet-test--in-flt forthlet-test-power
    (forthlet-test--line-of "▪ Sq")
    (let ((b (forthlet-definition-bounds)))
      (should (equal "     ▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧"
                     (buffer-substring (car b) (cdr b)))))))

(ert-deftest forthlet-bounds-macro-body ()
  (forthlet-test--in-flt forthlet-test-power
    (dolist (re '("▪ Twice!" "⌜" " +⌟$"))
      (forthlet-test--line-of re)
      (let ((b (forthlet-definition-bounds)))
        (should (string-match-p "\\`     ▪ Twice!" (buffer-substring (car b) (cdr b))))
        (should (string-suffix-p "⌟" (buffer-substring (car b) (cdr b))))))))

(ert-deftest forthlet-bounds-none ()
  (forthlet-test--in-flt forthlet-test-power
    (goto-char (point-min))
    (should-not (forthlet-definition-bounds))))

;;;; Against a real forthlet

(ert-deftest forthlet-run-send-definition ()
  (forthlet-run)
  (forthlet-test--in-flt forthlet-test-power
    (forthlet-test--line-of "▪ Power")
    (forthlet-test--mark)
    (forthlet-send-definition)
    (should (forthlet-test--wait-for "compiled Power")))
  (forthlet-test--forth "2 10 Power .")
  (should (forthlet-test--wait-for "1024")))

(ert-deftest forthlet-run-send-buffer ()
  (forthlet-run)
  (forthlet-test--in-flt (concat forthlet-test-power "\nSq(9)\n")
    (forthlet-test--mark)
    (forthlet-send-buffer)
    (should (forthlet-test--wait-for "compiled Power Sq"))
    (should (forthlet-test--wait-for "81")))
  (forthlet-test--forth "Twice! Quad Sq")
  (forthlet-test--forth "2 Quad .")
  (should (forthlet-test--wait-for "16")))

(ert-deftest forthlet-run-perr-jumps ()
  (forthlet-run)
  ;; The second ┊ of Power is one column right of its rail.  forthlet
  ;; names the rail's cell: row 4 of the text sent (line 6 of the buffer,
  ;; since the send starts at the ╭ on line 3), column 41.
  (let ((bad (replace-regexp-in-string "^                                        ┊    n"
                                       "                                         ┊    n"
                                       forthlet-test-power)))
    (forthlet-test--in-flt bad
      (forthlet-test--line-of "1 ⟶")
      (forthlet-test--mark)
      (forthlet-send-definition)
      (should (forthlet-test--wait-for "PERR RAIL 4:41"))
      (should (= 6 (line-number-at-pos)))
      (should (= 40 (- (point) (line-beginning-position))))
      (should (eq (char-after (1+ (point))) ?┊)))))

(ert-deftest forthlet-run-perr-region-offset ()
  (forthlet-run)
  ;; A region that starts mid-line: row 1's columns count from the region.
  (forthlet-test--in-flt "# a comment\nxx ▪ Bad ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * \n"
    (forthlet-test--mark)
    (forthlet-send-region (+ (point-min) 15) (point-max))
    (should (forthlet-test--wait-for "PERR BODY 1:26"))
    ;; Column 26 of the region is column 3 + 25 of line 2.
    (should (= 2 (line-number-at-pos)))
    (should (= 28 (- (point) (line-beginning-position))))))

(let ((ok (ert-run-tests-batch)))
  (when (get-buffer-process forthlet-buffer-name)
    (delete-process (get-buffer-process forthlet-buffer-name)))
  (kill-emacs (if (zerop (ert-stats-completed-unexpected ok)) 0 1)))
