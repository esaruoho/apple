"""Sublime Text side of bin/shelf. Installed by `shelf install` as a link in Packages/User.

1. Writes every file you open or look at to the shelf log, so the list keeps itself up to date.
2. Keeps at most `shelf_max_tabs` (default 40) clean tabs open, closing the one unused longest.
   A tab with unsaved text, or whose file is gone from disk, is never closed.

Card: features/shelf.feature
"""
import json
import os
import time

import sublime
import sublime_plugin

LOG = os.path.expanduser("~/.local/share/shelf/log.jsonl")
_used = {}      # view id -> last time it was looked at
_last = [None]  # last path logged


def log(path):
    if not path or path == _last[0]:
        return
    _last[0] = path
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(json.dumps({"t": time.time(), "path": path, "src": "sublime"}) + "\n")


def closable(view):
    name = view.file_name()
    return (name and not view.is_dirty() and not view.is_loading()
            and os.path.exists(name))


def enforce_cap():
    cap = sublime.load_settings("Preferences.sublime-settings").get("shelf_max_tabs", 40)
    if not cap:
        return
    active = set()
    views = []
    for w in sublime.windows():
        for g in range(w.num_groups()):
            v = w.active_view_in_group(g)
            if v:
                active.add(v.id())
        views += w.views()
    clean = [v for v in views if closable(v)]
    extra = len(clean) - cap
    for v in sorted(clean, key=lambda v: (_used.get(v.id(), 0), v.id())):
        if extra <= 0:
            break
        if v.id() not in active:
            v.close()
            extra -= 1


class ShelfListener(sublime_plugin.EventListener):
    def on_load(self, view):
        _used[view.id()] = time.time()
        log(view.file_name())
        sublime.set_timeout(enforce_cap, 1000)

    def on_activated(self, view):
        _used[view.id()] = time.time()
        log(view.file_name())

    def on_post_save(self, view):
        log(view.file_name())

    def on_close(self, view):
        _used.pop(view.id(), None)
