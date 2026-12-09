;;; forthlet-glyphs.el --- type Forthlet glyphs by alias  -*- lexical-binding: t -*-

;; Copyright (c) 2026 Michael A Wright
;; SPDX-License-Identifier: MIT

;;; Commentary:

;; `forthlet-glyphs-mode' turns `:mint' into ▪, `:Z' into ℤ, `:<-' into ⟵
;; and so on, the moment the alias is typed, like Espanso.  The aliases
;; come from glyphs.tsv beside this file: the same table the forthlet
;; REPL, the browser demo and the Espanso match file use.
;;
;;   (add-to-list 'load-path "~/github/sw-vibe-coding/forthlet/input")
;;   (require 'forthlet-glyphs)
;;   (add-to-list 'auto-mode-alist '("\\.flt\\'" . forthlet-glyphs-flt-mode))
;;
;; Undo (C-/) right after an expansion puts the alias back.
;; `forthlet-glyphs-insert' (C-c C-g in the mode) picks a glyph by name.

;;; Code:

(defgroup forthlet-glyphs nil
  "Type Forthlet glyphs by alias."
  :group 'editing)

(defcustom forthlet-glyphs-file
  (expand-file-name "glyphs.tsv"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "The alias table: lines of ALIAS TAB GLYPH TAB DESCRIPTION."
  :type 'file)

(defvar forthlet-glyphs--table nil
  "The aliases, as a list of (ALIAS GLYPH DESCRIPTION).")

(defun forthlet-glyphs-table ()
  "The alias table, read from `forthlet-glyphs-file' once."
  (or forthlet-glyphs--table
      (setq forthlet-glyphs--table
            (with-temp-buffer
              (let ((coding-system-for-read 'utf-8))
                (insert-file-contents forthlet-glyphs-file))
              (let (rows)
                (dolist (line (split-string (buffer-string) "\n" t))
                  (unless (string-prefix-p "#" line)
                    (let ((f (split-string line "\t")))
                      (when (>= (length f) 2)
                        (push (list (nth 0 f) (nth 1 f) (or (nth 2 f) "")) rows)))))
                (nreverse rows))))))

(defun forthlet-glyphs-expand-string (text)
  "TEXT with every alias replaced by its glyph, left to right."
  (let ((table (forthlet-glyphs-table)) (i 0) (out nil))
    (while (< i (length text))
      (let ((hit (and (eq (aref text i) ?:)
                      (seq-find (lambda (a) (string-prefix-p (car a) (substring text i)))
                                table))))
        (if hit
            (progn (push (nth 1 hit) out) (setq i (+ i (length (car hit)))))
          (push (string (aref text i)) out)
          (setq i (1+ i)))))
    (apply #'concat (nreverse out))))

(defun forthlet-glyphs-expand-region (start end)
  "Expand every alias between START and END."
  (interactive "r")
  (let ((text (buffer-substring-no-properties start end)))
    (save-excursion
      (delete-region start end)
      (goto-char start)
      (insert (forthlet-glyphs-expand-string text)))))

(defun forthlet-glyphs--after-insert ()
  "Replace an alias that the last typed character completed."
  (let ((hit (seq-find (lambda (a)
                         (let ((n (length (car a))))
                           (and (>= (- (point) (point-min)) n)
                                (string= (car a)
                                         (buffer-substring-no-properties (- (point) n) (point))))))
                       (forthlet-glyphs-table))))
    (when hit
      ;; Separate undo boundary: C-/ gives the alias back.
      (undo-boundary)
      (delete-region (- (point) (length (car hit))) (point))
      (insert (nth 1 hit)))))

(defun forthlet-glyphs-insert (glyph)
  "Insert GLYPH, chosen by alias or description."
  (interactive
   (let* ((rows (mapcar (lambda (a) (cons (format "%-9s %s  %s" (nth 0 a) (nth 1 a) (nth 2 a))
                                          (nth 1 a)))
                        (forthlet-glyphs-table))))
     (list (cdr (assoc (completing-read "Glyph: " rows nil t) rows)))))
  (insert glyph))

(defvar forthlet-glyphs-mode-map
  (let ((m (make-sparse-keymap)))
    (define-key m (kbd "C-c C-g") #'forthlet-glyphs-insert)
    m))

;;;###autoload
(define-minor-mode forthlet-glyphs-mode
  "Expand Forthlet glyph aliases (`:mint' to ▪, ...) as they are typed."
  :lighter " ▪"
  :keymap forthlet-glyphs-mode-map
  (if forthlet-glyphs-mode
      (add-hook 'post-self-insert-hook #'forthlet-glyphs--after-insert nil t)
    (remove-hook 'post-self-insert-hook #'forthlet-glyphs--after-insert t)))

;;;###autoload
(define-derived-mode forthlet-glyphs-flt-mode text-mode "Tuplet"
  "Major mode for Tuplet .flt source: 2D layout, glyph aliases on."
  (setq-local indent-tabs-mode nil)   ; tabs would break the 2D columns
  (electric-indent-local-mode -1)     ; so would re-indenting typed lines
  (setq-local comment-start "# ")
  (forthlet-glyphs-mode 1))

(provide 'forthlet-glyphs)
;;; forthlet-glyphs.el ends here
