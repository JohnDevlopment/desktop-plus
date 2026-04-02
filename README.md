# jdesktop

[![Tag](https://img.shields.io/github/tag/JohnDevlopment/desktop-plus)](https://github.com/ffevotte/desktop-plus/releases)
![GitHub License](https://img.shields.io/github/license/JohnDevlopment/desktop-plus?color=blue)

`jdesktop` is a fork of [desktop+](https://github.com/ffevotte/desktop-plus). In summary, `desktop+` (or `jdesktop` in this fork) extends `desktop` by providing more features related to sessions persistance.

1. Sessions are manipulated by name, and all information about them is stored
   inside a centralized directory.
2. In addition to saving buffers related to files, JDesktop also handles
   "special buffers". Currently, the following special buffer types are
   supported:
   - Compilation buffers (in `compilation-mode`)
   - Terminal buffers (in `term-mode`)
   - Org agenda & todo lists (in `org-agenda-mode`)
   - Indirect buffers (a.k.a clones)
   - Man pages (in `Man-mode`)
   - Shell buffers (in `shell-mode`)

## Installation

`jdesktop` must be installed manually. `jdesktop` depends on the following:
[`dash`](http://github.com/magnars/dash.el) and
[`f`](http://github.com/rejeep/f.el), which can be installed from melpa.

1. Clone the git repository:
```sh
git clone https://github.com/JohnDevlopment/desktop-plus.git
```

2. Tell Emacs where to find it, for example by adding a snippet like this in
   your `init.el` file:
   ```lisp
   (add-to-list 'load-path "/path/to/desktop-plus")
   (require 'jdesktop)
   ```

## Usage

### From Emacs

#### Named Sessions

- `jdesktop-create`  
  Create a new session and give it a name.
- `jdesktop-load`  
  Change the current session; the new session to be loaded is identified by its
  name, as given during session creation via `jdesktop-create`.
- `jdesktop-delete`  
  Delete a session; the new session to be loaded is identified by its name, as
  given during session creation via `jdesktop-create`.
- `jdesktop-unload`  
  Save and unload the current session.

As a special case, if the session name is left blank when calling one of the first three functions, a name is automatically derived from the current working directory.

One created or loaded, sessions are automatically saved when exiting Emacs or changing session.

#### Auto-Named Sessions

It is also possible to create and load sessions without specifying a name. These
sessions are then named after the current working directory. This can be done by
either leaving the name blank while calling `jdesktop-create`, `jdesktop-load`,
and `jdesktop-delete`, or by calling one of these functions:

- `jdesktop-create-auto`  
  Create a new auto-named session.
- `jdesktop-load-auto`  
  Load a previously created auto-named session.

### Customization

JDesktop defines a customization group with the following variables:

- `jdesktop-base-dir`  
  The base directory where all session information is stored. The default value
  is `"~/.emacs.d/desktops/"`.
- `jdesktop-frame-title-function`  
  Function called to get a new frame title format when the session changes. The
  function must accept the session name as a string argument and return a frame
  title format suitable as a value to `frame-title-format`.
