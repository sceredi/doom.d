;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)
(setq doom-font '"Iosevka 20")

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type 'relative)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/Documents/notes/")

(setq org-agenda-files '("~/Documents/notes/"))

(setq org-log-done t)

(setq
 default-directory "~"
 projectile-project-search-path '(
                                  "~/projects/"))

;; Disable autopair
(remove-hook 'doom-first-buffer-hook #'smartparens-global-mode)

;; Accept suggestion with ctrl+y
(after! company
  (map! :map company-active-map
        "C-y" #'company-complete-selection))

;; Fuzzy search
(after! orderless
  (setq orderless-matching-styles
        '(orderless-literal orderless-regexp orderless-flex)))

;; Automatically detect indentation
(use-package! dtrt-indent
  :hook (prog-mode . dtrt-indent-mode)
  :config
  (setq dtrt-indent-verbosity 0          ; no messages
        dtrt-indent-max-lines 2000))

(setq org-roam-node-display-template "${tags:20} ${title:100}")
(use-package org-roam
  :ensure t
  :init
  (setq org-roam-v2-ack t)
  :custom
  (org-roam-directory "~/Documents/RoamNotes")
  (org-roam-capture-templates
   '(
     ("d" "default" plain
      "%?"
      :if-new (file+head "%<%Y%m%d%H%M%S>-${slug}.org" "#+title: ${title}\n")
      :unnarrowed t)
     )
   )
  :config
  (org-roam-db-autosync-enable))

(defun my/org-roam-filter-by-tag (tag-name)
  (lambda (node)
    (member tag-name (org-roam-node-tags node))))

(defun my/org-roam-list-notes-by-tag (tag-name)
  (mapcar #'org-roam-node-file
          (seq-filter
           (my/org-roam-filter-by-tag tag-name)
           (org-roam-node-list))))

(defun my/org-roam-refresh-agenda-list ()
  (interactive)
  (setq org-agenda-files (my/org-roam-list-notes-by-tag "Agenda")))

;; Build the agenda list the first time for the session
(my/org-roam-refresh-agenda-list)

;; Load inline images
(setq org-startup-with-inline-images t)

;; org roam ui
(use-package! websocket
  :after org-roam)

(use-package! org-roam-ui
  :after org-roam ;; or :after org
  ;;         normally we'd recommend hooking orui after org-roam, but since org-roam does not have
  ;;         a hookable mode anymore, you're advised to pick something yourself
  ;;         if you don't care about startup time, use
  ;;  :hook (after-init . org-roam-ui-mode)
  :config
  (setq org-roam-ui-sync-theme t
        org-roam-ui-follow t
        org-roam-ui-update-on-save t
        org-roam-ui-open-on-start t))

(after! evil-snipe
  (evil-snipe-mode -1))

;; Evil keybindings for kubernetes-el buffers.
(use-package! kubernetes-evil
  :after kubernetes)

;;
;;; OpenCode

(defcustom my/opencode-projects-dir
  (or (car projectile-project-search-path) "~/projects/")
  "Directory `my/opencode-toggle-projects' starts OpenCode in."
  :type 'directory
  :group 'doom)

(defun my/opencode--buffer-name (dir)
  "Return the OpenCode buffer name for DIR."
  (format "*opencode:%s*"
          (directory-file-name (abbreviate-file-name dir))))

(defun my/opencode--here-dir ()
  "Return the directory `my/opencode-toggle' should use.
Projects take precedence over Org buffers."
  (cond
   ((doom-project-root))
   ((derived-mode-p 'org-mode)
    (or (and buffer-file-name (file-name-directory buffer-file-name))
        (bound-and-true-p org-directory)
        default-directory))
   (t (user-error "OpenCode: not in a project or an Org buffer"))))

(defun my/opencode--live-p (buffer)
  "Return non-nil if BUFFER has a live OpenCode process."
  (and (buffer-live-p buffer)
       (process-live-p (get-buffer-process buffer))))

(defun my/opencode--start (dir &optional force)
  "Start or reuse an OpenCode session in DIR.
With FORCE, kill any existing session for DIR first."
  (let* ((dir (file-name-as-directory (expand-file-name dir)))
         (name (my/opencode--buffer-name dir))
         (buffer (get-buffer name)))
    (when (and buffer (or force (not (my/opencode--live-p buffer))))
      (when (process-live-p (get-buffer-process buffer))
        (delete-process (get-buffer-process buffer)))
      (kill-buffer buffer)
      (setq buffer nil))
    (unless (my/opencode--live-p buffer)
      (unless (file-directory-p dir)
        (user-error "OpenCode: directory does not exist: %s" dir))
      (require 'vterm)
      (let ((vterm-buffer-name name)
            (vterm-shell (or (executable-find "opencode")
                             (user-error "OpenCode: `opencode' executable not found")))
            (vterm-kill-buffer-on-exit nil)
            (default-directory dir))
        ;; `vterm' displays the buffer; keep that out of the caller's window
        ;; layout, which `my/opencode--show' handles explicitly.
        (save-window-excursion
          (vterm))))
    (get-buffer name)))

(defun my/opencode--show (buffer)
  "Show BUFFER in a full-frame window."
  (let ((window (selected-window)))
    (when (window-dedicated-p window)
      (set-window-dedicated-p window nil))
    (switch-to-buffer buffer)
    (delete-other-windows)
    (set-window-parameter (selected-window) 'my/opencode buffer)))

(defun my/opencode--hide (window)
  "Hide WINDOW and restore the layout from before OpenCode was shown."
  (let ((wconf (frame-parameter nil 'my/opencode-wconf)))
    (set-frame-parameter nil 'my/opencode-wconf nil)
    (if (window-configuration-p wconf)
        (set-window-configuration wconf)
      (when (window-live-p window)
        (with-selected-window window
          (switch-to-buffer (other-buffer (current-buffer) t)))
        (when (not (one-window-p))
          (delete-window window))))))

(defun my/opencode--toggle (dir &optional force)
  "Toggle an OpenCode session in DIR.
With FORCE, restart the session."
  (let* ((buffer (my/opencode--start dir force))
         (window (get-window-with-predicate
                  (lambda (win) (window-parameter win 'my/opencode))
                  nil (selected-frame))))
    (cond
     ((and window (eq (window-parameter window 'my/opencode) buffer))
      (my/opencode--hide window))
     (window
      (with-selected-window window
        (switch-to-buffer buffer)
        (set-window-parameter window 'my/opencode buffer)))
     (t
      (set-frame-parameter nil 'my/opencode-wconf
                           (current-window-configuration))
      (my/opencode--show buffer)))))

(defun my/opencode-toggle (&optional force)
  "Toggle OpenCode for the current project or Org buffer.
With prefix argument FORCE, restart the session."
  (interactive "P")
  (my/opencode--toggle (my/opencode--here-dir) force))

(defun my/opencode-toggle-projects (&optional force)
  "Toggle OpenCode in `my/opencode-projects-dir'.
With prefix argument FORCE, restart the session."
  (interactive "P")
  (my/opencode--toggle my/opencode-projects-dir force))

(map! :leader
      :desc "OpenCode here"           "o l" #'my/opencode-toggle
      :desc "OpenCode in ~/projects"  "o L" #'my/opencode-toggle-projects)

;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.
