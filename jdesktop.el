;;; jdesktop.el --- Handle special buffers when saving & restoring sessions  -*- lexical-binding: t; -*-

;; Copyright (C) 2014-2015, 2026 François Févotte
;; Author:  John Russell (fork) <johndevlopment7@gmail.com>
;;          François Févotte (original author) <fevotte@gmail.com>
;; URL: https://github.com/JohnDevlopment/desktop-plus
;; Keywords: convenience, desktop, frames, tools
;; Package-Version: 0.1.7
;; Package-Requires: ((emacs "27.1") (dash "2.19.1") (f "20241003.1131"))

;; This file is NOT part of Emacs

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Change Log:

;; Tue Feb 18 3:32 PM 2024 -- renamed package to `jdesktop'
;; Fri Dec 9 7:01 PM 2022 -- added `desktop+-unload'
;; Thu Dec 29 7:33 PM 2022 -- added `desktop+-clear'
;; Fri Jan 6 5:26 AM CST 2023 -- added `desktop+-delete'

;;; Commentary:

;;     `jdesktop' extends `desktop' by providing more features related to
;;     sessions persistance.  It is based on `desktop+' but with a different
;;     name.

;; Centralized directory storing all desktop sessions:
;;
;;     Instead of relying on Emacs' starting directory to choose the session
;;     Emacs restarts, several functions are provided to manipulate sessions
;;     by name.
;;
;;     `jdesktop-create': create a new session and give it a name.
;;
;;     `jdesktop-load': change the current session; the new session to be loaded
;;          is identified by its name, as given during session creation using
;;          `desktop-create'.
;;
;;     `jdesktop-unload': close the current session.
;;
;;     `jdesktop-clear': close the other tabs and call `desktop-clear'.
;;
;;     `jdesktop-delete': delete a desktop session.
;;
;;     The currently active session is identified in the title bar.  You can
;;     customize `jdesktop-frame-title-function' to change the way the active
;;     session is displayed.
;;
;;     All sessions managed this way are stored in the directory given by
;;     `jdesktop-base-dir'.

;; Handling of special buffers:
;;
;;     Desktop sessions by default save only buffers associated to "real" files.
;;     Jdesktop extends this by handling also "special buffers", such as those
;;     in `compilation-mode' or `term-mode', or indirect buffers (aka clones).

;;; Code:
(eval-when-compile
  (require 'dash)
  (require 'org-agenda)
  (require 'man))

(require 'desktop)
(require 'f)


;; * Named sessions


;; ** Customizable options

(defgroup jdesktop nil
  "Handle special buffers when saving & restoring sessions."
  :group 'desktop
  :prefix "jdesktop-"
  :link '(url-link :tag "Github Repository" "https://github.com/JohnDevlopment/desktop-plus"))

(defcustom jdesktop-base-dir "~/.emacs.d/desktops/"
  "Base directory for desktop files."
  :group 'jdesktop
  :package-version '(jdesktop . "0.1.7")
  :type 'file)

(defcustom jdesktop-frame-title-function #'jdesktop--frame-title
  "Function returning the frame title when a desktop session is loaded.

This function must accept the desktop name as a string argument
and return a frame title format suitable for setting
`frame-title-format'"
  :group 'jdesktop
  :package-version '(jdesktop . "0.1.7")
  :type 'symbol)

(defcustom jdesktop-unload-hook nil
  "Hook run after `jdesktop-unload'."
  :group 'jdesktop
  :type 'hook
  :package-version '(jdesktop . "0.1.7"))

(defvar jdesktop-map nil "Keymap for jdesktop")


;; ** Entry points

;;;###autoload
(defun jdesktop-create (name)
  "Create a new session, identified by a name.
The session is created in a subdirectory of `jdesktop-base-dir'.
It can afterwards be reloaded using `jdesktop-load'.

As a special case, if NAME is left blank, the session is
automatically named after the current working directory."
  (interactive "MDesktop name: ")
  (desktop-kill)
  (setq desktop-dirname (jdesktop--dirname name))
  (make-directory desktop-dirname 'parents)
  (desktop-save desktop-dirname)
  (jdesktop--set-frame-title)
  (desktop-save-mode 1))

;;;###autoload
(defun jdesktop-create-auto ()
  "Create a new session, identified by the current working directory.
The session is created in a subdirectory of `jdesktop-base-dir'.
It can afterwards be reloaded using `jdesktop-load'."
  (interactive)
  (jdesktop-create ""))

;;;###autoload
(defun jdesktop-delete (name)
  "Delete the desktop under NAME."
  (interactive
   (list
    (completing-read "Desktop name: "
		     (remove "."
			     (remove ".."
				     (directory-files jdesktop-base-dir))))))
  (delete-directory (jdesktop--dirname name) t))

;;;###autoload
(defun jdesktop-load (name)
  "Load a session previously created using `jdesktop-create'.
NAME is the name which was given at session creation.  When
called interactively, it is asked in the minibuffer with
auto-completion.

As a special case, if NAME is left blank, the session is
automatically named after the current working directory."
  (interactive
   (list
    (completing-read "Desktop name: "
                     (remove "."
                             (remove ".."
                                     (directory-files jdesktop-base-dir))))))
  (jdesktop-unload)
  (jdesktop-clear)
  (desktop-change-dir (jdesktop--dirname name))
  (jdesktop--set-frame-title)
  (desktop-save-mode 1))

;;;###autoload
(defun jdesktop-unload ()
  "Unload the a session previously created using `jdesktop-create'."
  (interactive)
  (desktop-kill)
  (desktop-save-mode 0)
  (when desktop-dirname
    (desktop-save desktop-dirname t)
    (message (concat "saved " desktop-dirname ".emacs.desktop")))
  (setq desktop-dirname nil)
  (jdesktop--reset-frame-title)
  (run-hooks 'jdesktop-unload-hook))

;;;###autoload
(defun jdesktop-clear ()
  "Close all the tabs and call `desktop-clear'."
  (interactive)
  (with-demoted-errors "Unable to unload: %S"
    (jdesktop-unload))
  (tab-close-other)
  (desktop-clear))

;;;###autoload
(defun jdesktop-load-auto ()
  "Load a session previously created using `jdesktop-create-auto'.
The session is identified by the current working directory."
  (interactive)
  (jdesktop-load ""))

;;;###autoload
(defun jdesktop-default-bindings ()
  "Set the default bindings for jdesktop."
  (interactive)
  (define-prefix-command 'jdesktop-map)
  (global-set-key (kbd "C-c M-d") 'jdesktop-map)
  (define-key jdesktop-map "l" #'jdesktop-load)
  (define-key jdesktop-map "c" #'jdesktop-create)
  (define-key jdesktop-map (kbd "C-c") #'jdesktop-clear)
  (define-key jdesktop-map "d" #'jdesktop-delete)
  (define-key jdesktop-map "u" #'jdesktop-unload))


;; ** Inner workings

(defun jdesktop--dirname (name)
  "Path to the desktop identified by NAME.
As a special case, if NAME is blank, the directory is
identified by the current working directory.

This path is located under `jdesktop-base-dir'."
  (f-join jdesktop-base-dir
          (if (string= "" name)
              (replace-regexp-in-string "/" "-" (f-canonical default-directory))
            name)))

(defun jdesktop--frame-title (desktop-name)
  "Default frame title function for sessions.

Returns the following frame title format:
  '%b - Emacs [DESKTOP-NAME]'"
  (list (concat "%b - Emacs [" desktop-name "]")))

(defun jdesktop--set-frame-title ()
  "Set the frame title to show the currently active session."
  (setq frame-title-format
        (funcall jdesktop-frame-title-function
                 (file-name-nondirectory (directory-file-name desktop-dirname)))))

(defun jdesktop--reset-frame-title ()
  "Reset the frame title to Emacs' default."
  ;; multiple-frames
  (setq frame-title-format
	(concat "%b " invocation-name "@" (system-name))))


;; * Special buffers


;; ** Customizable options

(defvar jdesktop-special-buffer-handlers
  '(term-mode
    compilation-mode
    org-agenda-mode
    indirect-buffer
    Man-mode
    shell-mode)
  "List of special buffers to handle.")


;; ** Entry point

;;;###autoload
(defun jdesktop--advice--desktop-save (&rest args)
  "Also save special buffers."
  (jdesktop--buffers-save))
;;;###autoload
(advice-add 'desktop-save :before #'jdesktop--advice--desktop-save)

;;;###autoload
(defun jdesktop--advice--desktop-restore-frameset (&rest args)
  "Restore special buffers."
  (jdesktop--buffers-load))
;;;###autoload
(advice-add 'desktop-restore-frameset :before #'jdesktop--advice--desktop-restore-frameset)


;; ** Mode-specific handlers for special buffers

(defvar jdesktop--special-buffer-handlers-alist nil
  "Alist of handlers for special buffers.")

(defun jdesktop-add-handler (name pred save-fn load-fn)
  "Add handlers for special buffers.

NAME is a symbol identifying the handler for later activation or
deactivation.

PRED should be a unary function used as a predicate to determine
whether a buffer should be handled specially.  When called in a
buffer which should be handled, PRED should return non-nil.

SAVE-FN should be a function taking no parameter, returning a
list of all relevant parameters for the current buffer, which is
assumed to be in the given major mode.

LOAD-FN should be a function of the following form:

  (lambda (name &rest args) ...)

allowing to restore a buffer named NAME in major mode MODE,
from information stored in ARGS, as determined by SAVE-FN."
  (declare (indent 1))
  (push (list name pred save-fn load-fn)
        jdesktop--special-buffer-handlers-alist))


;; *** Terminals

(defun jdesktop--term-mode-hook ()
  (setq desktop-save-buffer #'jdesktop--terminal-save-buffer))

(defun jdesktop--terminal-save-buffer (dirname)
  "Return relevant parameters for saving a terminal buffer."
  (list :dir     default-directory
        :command (car (last (process-command
                             (get-buffer-process (current-buffer)))))))

(defun jdesktop--terminal-restore-buffer (file-name buffer-name misc)
  "Restore a terminal buffer."
  (when (null (get-buffer buffer-name))
    (let ((default-directory (plist-get misc :dir)))
      (with-current-buffer (term (plist-get misc :command))
        (rename-buffer buffer-name)
        (current-buffer)))))

(when (memq 'term-mode jdesktop-special-buffer-handlers)
  (add-hook 'term-mode-hook 'jdesktop--term-mode-hook)
  (add-to-list 'desktop-buffer-mode-handlers
               '(term-mode . jdesktop--terminal-restore-buffer)))


;; *** Compilation buffers

(defun jdesktop--compilation-mode-hook ()
  (setq desktop-save-buffer #'jdesktop--compilation-save-buffer))

(defun jdesktop--compilation-save-buffer (dirname)
  "Return relevant parameters for saving a compilation buffer."
  (list :command compilation-arguments
        :dir     compilation-directory))

(defun jdesktop--compilation-restore-buffer (file-name buffer-name misc)
  "Restore a compilation buffer."
  (with-current-buffer (get-buffer-create buffer-name)
    (compilation-mode)
    (set (make-local-variable 'compilation-arguments) (plist-get misc :command))
    (set (make-local-variable 'compilation-directory) (plist-get misc :dir))
    (current-buffer)))

(when (memq 'compilation-mode jdesktop-special-buffer-handlers)
  (add-hook 'compilation-mode-hook 'jdesktop--compilation-mode-hook)
  (add-to-list 'desktop-buffer-mode-handlers
               '(compilation-mode . jdesktop--compilation-restore-buffer)))


;; *** Org Agenda buffers

(defun jdesktop--org-agenda-mode-hook ()
  (setq desktop-save-buffer #'jdesktop--org-agenda-save-buffer))

(defun jdesktop--org-agenda-save-buffer (dirname)
  "Return relevant parameters for saving an org agenda buffer."
  (list :dir  default-directory
        :type org-agenda-type))

(defun jdesktop--org-agenda-restore-buffer (file-name buffer-name misc)
  "Restore an org agenda buffer."
  (let ((default-directory (plist-get misc :dir)))
    (save-window-excursion
      (cond
       ((eq (plist-get misc :type) 'todo)
        (org-todo-list))
       ((eq (plist-get misc :type) 'agenda)
        (org-agenda-list))
       (t
        (error "unknown org-agenda-type")))
      (rename-buffer buffer-name)
      (current-buffer))))

(when (memq 'org-agenda-mode jdesktop-special-buffer-handlers)
  (add-hook 'org-agenda-mode-hook 'jdesktop--org-agenda-mode-hook)
  (add-to-list 'desktop-buffer-mode-handlers
               '(org-agenda-mode . jdesktop--org-agenda-restore-buffer)))


;; *** Clones (indirect buffers)

(jdesktop-add-handler 'indirect-buffer
		      #'buffer-base-buffer

		      (lambda ()
			`(:base ,(buffer-name (buffer-base-buffer))))

		      (lambda (name &rest args)
			(with-current-buffer (get-buffer (plist-get args :base))
			  (clone-indirect-buffer name nil))))


;; *** Man-mode buffers

(defun jdesktop--Man-mode-hook ()
  (setq desktop-save-buffer #'jdesktop--Man-save-buffer))

(defun jdesktop--Man-save-buffer (dirname)
  "Return relevant parameters for saving a `Man-mode' buffer."
  (list :arguments Man-arguments))

(defun jdesktop--Man-restore-buffer (file-name buffer-name misc)
  "Restore a `Man-mode' buffer."
  (with-current-buffer (man (plist-get misc :arguments))
    (rename-buffer buffer-name)))

(when (memq 'Man-mode jdesktop-special-buffer-handlers)
  (add-hook 'Man-mode-hook 'jdesktop--Man-mode-hook)
  (add-to-list 'desktop-buffer-mode-handlers
               '(Man-mode . jdesktop--Man-restore-buffer)))


;; *** shell-mode

(defun jdesktop--shell-mode-hook ()
  (setq desktop-save-buffer #'jdesktop--shell-save-buffer))

(defun jdesktop--shell-save-buffer (dirname)
  "Return relevant parameters for saving a `shell-mode' buffer.

Currently, it saves and restores the current working directory.

The text in the buffer, as well as environment variables, shell
variables and other state are lost."
  (list :dir default-directory))

(defun jdesktop--shell-restore-buffer (file-name buffer-name misc)
  "Restore a `shell-mode' buffer."
  (let* ((dir (plist-get misc :dir))
         (default-directory (if (file-directory-p dir) dir "/")))
    (with-current-buffer (shell)
      (rename-buffer buffer-name))))

(when (memq 'shell-mode jdesktop-special-buffer-handlers)
  (add-hook 'shell-mode-hook 'jdesktop--shell-mode-hook)
  (add-to-list 'desktop-buffer-mode-handlers
               '(shell-mode . jdesktop--shell-restore-buffer)))


;; ** Inner workings

(defun jdesktop--buffers-file ()
  "Name of the file where special buffers configuration will be saved."
  (f-join desktop-dirname ".emacs-buffers"))

(defun jdesktop--create-buffer (key name &rest args)
  "Recreate a special buffer from saved parameters.

KEY identifies the special buffer type, as registered in
`jdesktop-special-buffer-handlers'.

NAME is the name of the buffer.

ARGS is the relevant buffer parameters, as determined by the
registered save handler.  These parameters will be restored by
calling the load handler."
  (let ((handler (assq key jdesktop--special-buffer-handlers-alist)))
    (when handler
      (apply (nth 3 handler) name args))))

(defun jdesktop--buffers-save ()
  "Persistently save special buffers.
Information is kept in the file pointed to by `jdesktop--buffers-file'."
  (with-temp-buffer
    (mapc (lambda (b)
            (let ((data
                   (with-current-buffer b
                     (let ((handler
                            (--first
                             (and (memq (nth 0 it) jdesktop-special-buffer-handlers)
                                  (funcall (nth 1 it)))
                             jdesktop--special-buffer-handlers-alist)))
                       (when handler
                         (append `(jdesktop--create-buffer
                                   (quote ,(nth 0 handler))
                                   ,(buffer-name))
                                 (funcall (nth 2 handler))))))))
              (if data
                  (pp data (current-buffer)))))
          (buffer-list))
    (write-region nil nil (jdesktop--buffers-file) nil 'quiet)))

(defun jdesktop--buffers-load ()
  "Load special buffers from the persistent session file.
Information is kept in the file pointed to by
`jdesktop-jdesktop--buffers-file'."
  (when (file-exists-p (jdesktop--buffers-file))
    (load-file (jdesktop--buffers-file))))

(provide 'jdesktop)
;;; jdesktop.el ends here
