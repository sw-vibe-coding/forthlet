;;; forthlet-inferior.el --- run forthlet in Emacs and send 2D definitions  -*- lexical-binding: t -*-

;; Copyright (c) 2026 Michael A Wright
;; SPDX-License-Identifier: MIT

;;; Commentary:

;; M-x forthlet-run starts forthlet (with the Tuplet front end loaded) in a
;; comint buffer, *forthlet*.  In a .flt buffer (`forthlet-glyphs-flt-mode'):
;;
;;   C-c C-c  send the 2D definition at point: the lines from its ╭ (or ⌜)
;;            to the matching ╰ (or ⌟), its ▪ row among them, or the ▪ row
;;            of a one-row definition
;;   C-c C-r  send the region
;;   C-c C-b  send the buffer
;;   C-c C-z  show the *forthlet* buffer
;;
;; The text goes to Forth raw, between FLT{ and }FLT, so glyphs and
;; columns arrive intact, and FLT-SRC TUPLET-ROWS compiles it: the verbs
;; are callable at the prompt at once and its call rows run.  When forthlet
;; answers PERR KIND row:col, point moves to that cell of the source
;; buffer (row 1 is the first line sent).
;;
;;   (add-to-list 'load-path "~/github/sw-vibe-coding/forthlet/input")
;;   (require 'forthlet-inferior)
;;   (add-to-list 'auto-mode-alist '("\\.flt\\'" . forthlet-glyphs-flt-mode))

;;; Code:

(require 'comint)
(require 'forthlet-glyphs)

(defgroup forthlet-inferior nil
  "Run forthlet in Emacs."
  :group 'forthlet-glyphs)

(defconst forthlet-inferior--dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defcustom forthlet-program
  (let ((built (expand-file-name "../forth/target/release/forthlet"
                                 forthlet-inferior--dir)))
    (if (file-executable-p built) built "forthlet"))
  "The forthlet program: this checkout's release build if there is one."
  :type 'string)

(defcustom forthlet-program-args '("-e" "INCLUDE tuplet.fth")
  "Arguments for `forthlet-program'.  The default loads the Tuplet front end."
  :type '(repeat string))

(defvar forthlet-buffer-name "*forthlet*"
  "The name of the forthlet process buffer.")

(defvar forthlet-inferior--origin nil
  "Where the last text sent came from: (BUFFER LINE COLUMN), or nil.
LINE is the source line of row 1; COLUMN is the column (0-based, in
characters) where row 1 began, which offsets row 1 only.")

(defvar forthlet-inferior--pending ""
  "Output since the last send that has not yet been searched for PERR.")

(defconst forthlet-inferior--perr-re
  "PERR \\([A-Za-z]+\\) \\([0-9]+\\):\\([0-9]+\\|end\\)"
  "A forthlet parse error: kind, row, and column (or end of the row).")

;;;; The process buffer

(define-derived-mode forthlet-inferior-mode comint-mode "Forthlet"
  "Major mode for the forthlet process buffer."
  (setq-local comint-prompt-regexp "^\\(…\\)? *")
  (setq-local comint-prompt-read-only nil)
  (add-hook 'comint-output-filter-functions #'forthlet-inferior--watch nil t))

(defun forthlet-inferior-process ()
  "The running forthlet process, or nil."
  (get-buffer-process forthlet-buffer-name))

;;;###autoload
(defun forthlet-run ()
  "Start forthlet in a comint buffer (or show the running one)."
  (interactive)
  (let ((buf (get-buffer-create forthlet-buffer-name)))
    (unless (comint-check-proc buf)
      (with-current-buffer buf
        (let ((process-environment (cons "TERM=dumb" process-environment)))
          (apply #'make-comint-in-buffer "forthlet" buf
                 forthlet-program nil forthlet-program-args))
        (set-process-coding-system (get-buffer-process buf) 'utf-8 'utf-8)
        (forthlet-inferior-mode)))
    (when (called-interactively-p 'interactive)
      (pop-to-buffer buf))
    buf))

(defun forthlet-switch-to-process ()
  "Show the forthlet process buffer, starting forthlet if needed."
  (interactive)
  (pop-to-buffer (forthlet-run)))

;;;; Sending

(defun forthlet-inferior--wrap (text)
  "TEXT as forthlet's raw 2D input, compiled by the Tuplet front end."
  (concat "FLT{\n" (string-trim-right text "\n+") "\n}FLT\nFLT-SRC TUPLET-ROWS\n"))

(defun forthlet-send-text (text &optional buffer line column)
  "Send TEXT to forthlet as 2D source.
BUFFER, LINE and COLUMN say where its row 1 is, for PERR jumps."
  (let ((proc (get-buffer-process (forthlet-run))))
    (setq forthlet-inferior--origin (and buffer (list buffer line (or column 0)))
          forthlet-inferior--pending "")
    (comint-send-string proc (forthlet-inferior--wrap text))))

(defun forthlet-send-region (start end)
  "Send the text from START to END to forthlet as 2D source."
  (interactive "r")
  (save-excursion
    (goto-char start)
    (forthlet-send-text (buffer-substring-no-properties start end)
                        (current-buffer) (line-number-at-pos start)
                        (- start (line-beginning-position)))))

(defun forthlet-send-buffer ()
  "Send the whole buffer to forthlet as 2D source."
  (interactive)
  (forthlet-send-region (point-min) (point-max)))

(defun forthlet-inferior--balance ()
  "Rails and quotes opened less closed on the current line."
  (let ((n 0))
    (dolist (c (string-to-list (buffer-substring-no-properties
                                (line-beginning-position) (line-end-position)))
               n)
      (cond ((memq c '(?╭ ?⌜)) (setq n (1+ n)))
            ((memq c '(?╰ ?⌟)) (setq n (1- n)))))))

(defun forthlet-inferior--block-end ()
  "From a line that opens rails, the start of the line that closes them."
  (save-excursion
    (let ((n 0) (go t))
      (while go
        (setq n (+ n (forthlet-inferior--balance)))
        (if (or (<= n 0) (eobp) (/= 0 (forward-line 1)))
            (setq go nil)))
      (line-beginning-position))))

(defun forthlet-inferior--mint-awaiting-body-p ()
  "Whether the current line is a ▪ row that ends in ⟵ (its body follows)."
  (string-match-p "▪.*⟵[ \t]*$"
                  (buffer-substring-no-properties (line-beginning-position)
                                                  (line-end-position))))

(defun forthlet-definition-bounds ()
  "The lines of the 2D definition at point, as (START . END), or nil.
START is the beginning of its first line and END the end of its last."
  (save-excursion
    (let ((here (line-beginning-position)) found)
      ;; A ▪ row whose body (a ⌜ … ⌟ quote) starts on the next line.
      (when (forthlet-inferior--mint-awaiting-body-p)
        (save-excursion
          (when (and (= 0 (forward-line 1)) (> (forthlet-inferior--balance) 0))
            (setq found (cons here (forthlet-inferior--block-end))))))
      ;; Else the nearest line at or above point that opens rails and
      ;; whose block reaches down to point.
      (unless found
        (save-excursion
          (let ((go t))
            (while go
              (when (> (forthlet-inferior--balance) 0)
                (let ((end (forthlet-inferior--block-end)))
                  (when (>= end here)
                    (setq found (cons (line-beginning-position) end) go nil))))
              (when (and go (or (bobp) (/= 0 (forward-line -1))))
                (setq go nil))))))
      ;; Else a one-row definition.
      (when (and (not found)
                 (string-match-p "▪" (buffer-substring-no-properties
                                      here (line-end-position))))
        (setq found (cons here here)))
      (when found
        ;; A ▪ row ending in ⟵ just above the block is its head.
        (goto-char (car found))
        (when (and (= 0 (forward-line -1))
                   (forthlet-inferior--mint-awaiting-body-p))
          (setcar found (line-beginning-position)))
        (goto-char (cdr found))
        (cons (car found) (line-end-position))))))

(defun forthlet-send-definition ()
  "Send the 2D definition at point to forthlet."
  (interactive)
  (let ((b (forthlet-definition-bounds)))
    (unless b (user-error "No 2D definition at point (no ╭ … ╰ or ▪ row)"))
    (forthlet-send-region (car b) (cdr b))))

;;;; PERR row:col: jump to the cell

(defun forthlet-inferior--goto (kind row col)
  "Move point in the source of the last send to ROW and COL (both from 1).
COL is nil for the end of the row.  KIND names the error."
  (pcase-let ((`(,buf ,line ,column) forthlet-inferior--origin))
    (when (buffer-live-p buf)
      (with-current-buffer buf
        (goto-char (point-min))
        (forward-line (+ line row -2))
        (if (null col)
            (end-of-line)
          (forward-char (min (+ (1- col) (if (= row 1) column 0))
                             (- (line-end-position) (point)))))
        (let ((pos (point)))
          (dolist (w (get-buffer-window-list buf nil t))
            (set-window-point w pos))))
      (message "PERR %s at %d:%s" kind (+ line row -1)
               (if col (number-to-string col) "end")))))

(defun forthlet-inferior--watch (output)
  "Look for the first PERR in OUTPUT since the last send, and jump to it."
  (when forthlet-inferior--origin
    (setq forthlet-inferior--pending (concat forthlet-inferior--pending output))
    (when (string-match forthlet-inferior--perr-re forthlet-inferior--pending)
      (let ((kind (match-string 1 forthlet-inferior--pending))
            (row (string-to-number (match-string 2 forthlet-inferior--pending)))
            (col (match-string 3 forthlet-inferior--pending)))
        (forthlet-inferior--goto kind row
                                 (unless (equal col "end") (string-to-number col)))
        ;; Only the first error of a send moves point.
        (setq forthlet-inferior--origin nil
              forthlet-inferior--pending "")))))

;;;; Keys in .flt buffers

(define-key forthlet-glyphs-flt-mode-map (kbd "C-c C-c") #'forthlet-send-definition)
(define-key forthlet-glyphs-flt-mode-map (kbd "C-c C-r") #'forthlet-send-region)
(define-key forthlet-glyphs-flt-mode-map (kbd "C-c C-b") #'forthlet-send-buffer)
(define-key forthlet-glyphs-flt-mode-map (kbd "C-c C-z") #'forthlet-switch-to-process)

(provide 'forthlet-inferior)
;;; forthlet-inferior.el ends here
