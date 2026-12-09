;;; forthlet-glyphs-test.el --- batch test: emacs --batch -l input/forthlet-glyphs-test.el
;; Types every examples/*.flt as aliases, one key at a time, in
;; forthlet-glyphs-flt-mode, and checks the buffer is the example again.
(require 'seq)
(load (expand-file-name "forthlet-glyphs.el" (file-name-directory load-file-name)))
(let* ((root (expand-file-name ".." (file-name-directory load-file-name)))
       (by-glyph (mapcar (lambda (a) (cons (nth 1 a) (car a))) (forthlet-glyphs-table)))
       (n 0))
  (dolist (f (directory-files (expand-file-name "examples" root) t "\\.flt\\'"))
    (let* ((src (with-temp-buffer (let ((coding-system-for-read 'utf-8)) (insert-file-contents f)) (buffer-string)))
           (typed (mapconcat (lambda (c) (or (cdr (assoc (string c) by-glyph)) (string c))) src "")))
      (with-temp-buffer
        (forthlet-glyphs-flt-mode)
        (dolist (c (string-to-list typed))
          (let ((last-command-event c)) (self-insert-command 1)))
        (unless (string= (buffer-string) src)
          (message "FAIL typed %s:\n%s" f (buffer-string)) (kill-emacs 1)))
      (unless (string= (forthlet-glyphs-expand-string typed) src)
        (message "FAIL expand %s" f) (kill-emacs 1))
      (setq n (+ n 2))))
  ;; Undo right after an expansion gives the alias back.
  (with-temp-buffer
    (buffer-enable-undo)
    (forthlet-glyphs-mode 1)
    (dolist (c (string-to-list "x :mint")) (let ((last-command-event c)) (self-insert-command 1)))
    (unless (string= (buffer-string) "x ▪") (message "FAIL mint: %s" (buffer-string)) (kill-emacs 1))
    (undo-boundary) (setq last-command (quote self-insert-command)) (undo)
    (unless (string= "x :mint" (buffer-string)) (message "FAIL undo: %s" (buffer-string)) (kill-emacs 1))
    (setq n (1+ n)))
  (message "forthlet-glyphs.el: %d checks passed" n))
