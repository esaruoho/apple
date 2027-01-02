#!/usr/bin/env python3
"""reminders_export — Apple Reminders → Markdown vault.

Hybrid AppleScript driver. One osascript call per command, batched output.
Outputs one .md file per reminder, organized by list, with YAML frontmatter.
Incremental: skips reminders whose modification date is unchanged.

Write actions: `create` and `complete`. Looking things up reads Reminders' own
database (read-only, instant). Changes go through EventKit, Apple's own API, in
about a second; without that permission, through Reminders' AppleScript, which
can take over a minute per change on a large library.
FEATURE-CARD >> features/exporter-writes.feature
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sqlite3
import subprocess
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CONFIG = ROOT / "config.json"
DEFAULT_ENV = ROOT / ".env"
STATE_FILE = ROOT / ".state.json"

US = "\x1f"  # unit separator between fields
RS = "\x1e"  # record separator between reminders


def load_env() -> dict[str, str]:
    env: dict[str, str] = {}
    if DEFAULT_ENV.exists():
        for line in DEFAULT_ENV.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            env[k.strip()] = os.path.expanduser(v.strip().strip('"').strip("'"))
    env.setdefault("VAULT_PATH", os.path.expanduser("~/reminders-vault"))
    env["VAULT_PATH"] = os.path.expanduser(env["VAULT_PATH"])
    env.setdefault("INCLUDE_COMPLETED", "false")
    return env


def load_config() -> dict:
    if DEFAULT_CONFIG.exists():
        return json.loads(DEFAULT_CONFIG.read_text())
    return {"lists": []}


def load_state() -> dict:
    if STATE_FILE.exists():
        return json.loads(STATE_FILE.read_text())
    return {"reminders": {}, "last_run": None}


def save_state(state: dict) -> None:
    STATE_FILE.write_text(json.dumps(state, indent=2, default=str))


def osascript(src: str) -> str:
    proc = subprocess.run(
        ["osascript", "-e", src],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr)
        raise RuntimeError(f"osascript failed (exit {proc.returncode})")
    return proc.stdout


def list_lists() -> list[dict]:
    src = f'''
    set US to (ASCII character 31)
    set RS to (ASCII character 30)
    set out to ""
    tell application "Reminders"
        repeat with L in lists
            set out to out & (id of L) & US & (name of L) & US & (count of reminders of L) & RS
        end repeat
    end tell
    return out
    '''
    raw = osascript(src)
    items = []
    for rec in raw.split(RS):
        rec = rec.strip()
        if not rec:
            continue
        parts = rec.split(US)
        if len(parts) >= 3:
            items.append({"id": parts[0], "name": parts[1], "count": int(parts[2] or 0)})
    return items


def _iso(applescript_date_var: str) -> str:
    """Emit AppleScript that converts a date variable to ISO 8601 via component access."""
    return (
        f'((year of {applescript_date_var}) as text) & "-" & '
        f'(text -2 thru -1 of ("0" & ((month of {applescript_date_var}) as integer))) & "-" & '
        f'(text -2 thru -1 of ("0" & (day of {applescript_date_var}))) & "T" & '
        f'(text -2 thru -1 of ("0" & (hours of {applescript_date_var}))) & ":" & '
        f'(text -2 thru -1 of ("0" & (minutes of {applescript_date_var}))) & ":" & '
        f'(text -2 thru -1 of ("0" & (seconds of {applescript_date_var})))'
    )


def _iso_loop(var: str, dest: str, src_list: str) -> str:
    return f'''
    set {dest} to {{}}
    repeat with i_ from 1 to (count of {src_list})
        set d to item i_ of {src_list}
        if d is missing value then
            set end of {dest} to ""
        else
            set end of {dest} to {_iso("d")}
        end if
    end repeat
    '''


def fetch_reminders(list_name: str, include_completed: bool) -> list[dict]:
    """Return all reminders in a list as dicts. Uses parallel-array pattern (fast)."""
    completed_filter = "" if include_completed else "whose completed is false"
    safe_name = list_name.replace('"', '\\"')
    src = f'''
    set US to (ASCII character 31)
    set RS to (ASCII character 30)
    tell application "Reminders"
        set theList to first list whose name is "{safe_name}"
        set ids_ to id of (every reminder of theList {completed_filter})
        set names_ to name of (every reminder of theList {completed_filter})
        set comp_ to completed of (every reminder of theList {completed_filter})
        set prio_ to priority of (every reminder of theList {completed_filter})
        set flag_ to flagged of (every reminder of theList {completed_filter})
        set body_ to body of (every reminder of theList {completed_filter})
        set cre_ to creation date of (every reminder of theList {completed_filter})
        set mod_ to modification date of (every reminder of theList {completed_filter})
        set due_ to due date of (every reminder of theList {completed_filter})
        set compd_ to completion date of (every reminder of theList {completed_filter})
    end tell

    {_iso_loop("d", "creISO", "cre_")}
    {_iso_loop("d", "modISO", "mod_")}
    {_iso_loop("d", "dueISO", "due_")}
    {_iso_loop("d", "compdISO", "compd_")}

    set out to ""
    set n to count of ids_
    repeat with i from 1 to n
        set rbody to item i of body_
        if rbody is missing value then set rbody to ""
        set out to out & (item i of ids_) & US & (item i of names_) & US & ((item i of comp_) as text) & US & ((item i of prio_) as text) & US & ((item i of flag_) as text) & US & (item i of creISO) & US & (item i of modISO) & US & (item i of dueISO) & US & (item i of compdISO) & US & rbody & RS
    end repeat
    return out
    '''
    raw = osascript(src)
    items = []
    for rec in raw.split(RS):
        if not rec.strip():
            continue
        parts = rec.split(US)
        if len(parts) < 10:
            continue
        items.append({
            "id": parts[0],
            "name": parts[1],
            "completed": parts[2].strip().lower() == "true",
            "priority": int(parts[3] or 0),
            "flagged": parts[4].strip().lower() == "true",
            "creation_date": parts[5],
            "modification_date": parts[6],
            "due_date": parts[7],
            "completion_date": parts[8],
            "body": parts[9].rstrip("\n"),
            "list": list_name,
        })
    return items


SLUG_RE = re.compile(r"[^a-zA-Z0-9._-]+")


def slugify(s: str, max_len: int = 80) -> str:
    s = SLUG_RE.sub("-", s).strip("-")
    return (s[:max_len] or "untitled").lower()


def write_reminder(env: dict, r: dict) -> Path:
    list_dir = Path(env["VAULT_PATH"]) / slugify(r["list"])
    list_dir.mkdir(parents=True, exist_ok=True)
    date_prefix = (r["creation_date"] or "")[:10] or "undated"
    fname = f"{date_prefix}__{slugify(r['name'])}__{r['id'].split('/')[-1][:8]}.md"
    path = list_dir / fname

    fm = {
        "id": r["id"],
        "title": r["name"],
        "list": r["list"],
        "completed": r["completed"],
        "priority": r["priority"],
        "flagged": r["flagged"],
        "creation_date": r["creation_date"],
        "modification_date": r["modification_date"],
        "due_date": r["due_date"],
        "completion_date": r["completion_date"],
    }
    lines = ["---"]
    for k, v in fm.items():
        if isinstance(v, str):
            v = v.replace('"', '\\"')
            lines.append(f'{k}: "{v}"')
        else:
            lines.append(f"{k}: {json.dumps(v)}")
    lines.append("---")
    lines.append("")
    lines.append(f"# {r['name']}")
    lines.append("")
    if r["body"]:
        lines.append(r["body"])
        lines.append("")
    path.write_text("\n".join(lines))
    return path


def cmd_lists(args) -> int:
    items = list_lists()
    for L in items:
        print(f"{L['count']:>5}  {L['name']}")
    print(f"\n{len(items)} list(s)")
    return 0


def cmd_status(args) -> int:
    state = load_state()
    print(f"Vault: {load_env()['VAULT_PATH']}")
    print(f"Last run: {state.get('last_run') or 'never'}")
    print(f"Tracked reminders: {len(state.get('reminders', {}))}")
    by_list: dict[str, int] = {}
    for v in state.get("reminders", {}).values():
        by_list[v.get("list", "?")] = by_list.get(v.get("list", "?"), 0) + 1
    for k, n in sorted(by_list.items()):
        print(f"  {n:>5}  {k}")
    return 0


def cmd_export(args) -> int:
    env = load_env()
    cfg = load_config()
    state = load_state()
    include_completed = (
        args.include_completed
        or env.get("INCLUDE_COMPLETED", "false").lower() == "true"
    )

    if args.lists:
        targets = [s.strip() for s in args.lists.split(",") if s.strip()]
    elif args.all:
        targets = [L["name"] for L in list_lists()]
    else:
        targets = cfg.get("lists") or []
    if not targets:
        print("No lists selected. Pass --lists A,B or --all, or fill config.json.", file=sys.stderr)
        return 2

    Path(env["VAULT_PATH"]).mkdir(parents=True, exist_ok=True)
    tracked = state.setdefault("reminders", {})
    written = unchanged = 0

    for name in targets:
        print(f"→ {name}")
        try:
            reminders = fetch_reminders(name, include_completed)
        except RuntimeError as e:
            print(f"  ! {e}", file=sys.stderr)
            continue
        for r in reminders:
            prev = tracked.get(r["id"])
            if not args.force and prev and prev.get("modification_date") == r["modification_date"]:
                unchanged += 1
                continue
            path = write_reminder(env, r)
            tracked[r["id"]] = {
                "list": r["list"],
                "modification_date": r["modification_date"],
                "path": str(path),
            }
            written += 1
        print(f"  wrote {written}, unchanged {unchanged} so far")

    state["last_run"] = datetime.now(timezone.utc).isoformat()
    save_state(state)
    print(f"\nDone. {written} written, {unchanged} unchanged.")
    return 0


# =====================================================================
# Write actions
# =====================================================================

STORES = Path(os.path.expanduser(os.environ.get(
    "REMINDERS_STORES",
    "~/Library/Group Containers/group.com.apple.reminders/Container_v1/Stores")))
PRIORITY = {"none": 0, "high": 1, "medium": 5, "low": 9}


def query_store(sql: str, params: tuple = ()) -> list[tuple]:
    """Run a read-only query over every Reminders account database."""
    rows: list[tuple] = []
    opened = 0
    err = None
    for f in sorted(STORES.glob("Data-*.sqlite")):
        try:
            con = sqlite3.connect(f"{f.as_uri()}?mode=ro", uri=True, timeout=5)
            try:
                rows += con.execute(sql, params).fetchall()
                opened += 1
            finally:
                con.close()
        except sqlite3.Error as e:
            if "no such table" not in str(e):     # an unused account's store can lack the tables
                err = e
    if not opened or err:
        raise SystemExit(f"Cannot read the Reminders database in {STORES} ({err or 'not found'}).\n"
                         "The terminal needs Full Disk Access (System Settings > Privacy & Security).")
    return rows


def _uuid(ck: str | None, blob: bytes | None) -> str:
    if ck:
        return ck
    h = (blob or b"").hex().upper()
    return f"{h[:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:]}" if len(h) == 32 else ""


def store_lists() -> list[dict]:
    return [{"id": _uuid(ck, blob), "name": name} for ck, blob, name in query_store(
        "select ZCKIDENTIFIER, ZIDENTIFIER, ZNAME from ZREMCDBASELIST "
        "where ZMARKEDFORDELETION=0 and ZNAME is not null and coalesce(ZISGROUP,0)=0 "
        "and ZSMARTLISTTYPE is null")]


def store_reminders(completed: bool) -> list[dict]:
    return [{"id": _uuid(ck, blob), "name": title or "", "list": lst} for ck, blob, title, lst in query_store(
        "select r.ZCKIDENTIFIER, r.ZIDENTIFIER, r.ZTITLE, l.ZNAME from ZREMCDREMINDER r "
        "join ZREMCDBASELIST l on l.Z_PK = r.ZLIST "
        "where r.ZMARKEDFORDELETION=0 and l.ZMARKEDFORDELETION=0 and r.ZCOMPLETED=? "
        "order by r.ZCREATIONDATE desc", (1 if completed else 0,))]


def pick_list(lists: list[dict], name: str) -> dict:
    hits = [L for L in lists if L["name"] == name] or \
           [L for L in lists if L["name"].casefold() == name.casefold()]
    if len(hits) == 1:
        return hits[0]
    if hits:
        raise SystemExit(f"{len(hits)} lists are called {name!r}; rename one first.")
    raise SystemExit(f"No list called {name!r}. Lists: " + ", ".join(sorted(L["name"] for L in lists)))


def pick_reminder(items: list[dict], sel: str, list_name: str | None = None) -> dict:
    """Exactly one reminder, or stop: id / id prefix, exact title, then part of a title."""
    if not sel.strip():
        raise SystemExit("Say which reminder: part of its title, or its id.")
    if list_name:
        items = [r for r in items if r["list"].casefold() == list_name.casefold()]
    key = sel.strip().casefold()
    ident = key.split("://")[-1]
    hits = [r for r in items if r["id"].casefold().startswith(ident)] \
        if re.fullmatch(r"[0-9a-f-]{8,36}", ident) else []
    hits = hits or [r for r in items if r["name"].strip().casefold() == key] \
        or [r for r in items if key in r["name"].casefold()]
    if len(hits) == 1:
        return hits[0]
    if not hits:
        raise SystemExit(f"No reminder matches {sel!r}" + (f" in {list_name!r}." if list_name else "."))
    shown = "\n".join(f"  {r['id'][:8]}  {r['list']}: {r['name']}" for r in hits[:15])
    more = f"\n  ... and {len(hits) - 15} more" if len(hits) > 15 else ""
    raise SystemExit(f"{sel!r} matches {len(hits)} reminders, nothing changed:\n{shown}{more}\n"
                     "Use the id in front, or --list.")


def parse_due(text: str, now: datetime | None = None) -> tuple[datetime, bool]:
    """'2027-01-15', 'tomorrow', '+3d', each with an optional HH:MM → (when, all_day)."""
    now = now or datetime.now()
    m = re.fullmatch(r"(today|tomorrow|\+\d+d|\d{4}-\d{2}-\d{2})(?:[ T](\d{1,2}):(\d{2}))?",
                     text.strip().lower())
    bad = SystemExit(f"Cannot read the date {text!r}. Use YYYY-MM-DD, today, tomorrow or +3d, "
                     "with an optional HH:MM after it.")
    if not m:
        raise bad
    day = m.group(1)
    try:
        if day[0] == "+":
            base = now + timedelta(days=int(day[1:-1]))
        elif day in ("today", "tomorrow"):
            base = now + timedelta(days=int(day == "tomorrow"))
        else:
            base = datetime.strptime(day, "%Y-%m-%d")
        when = base.replace(hour=int(m.group(2) or 0), minute=int(m.group(3) or 0), second=0, microsecond=0)
    except (ValueError, OverflowError):
        raise bad
    return when, m.group(2) is None


def run_reminders(src: str, argv: list[str]) -> str:
    """Run AppleScript with the user's text as arguments, never pasted into the source."""
    proc = subprocess.run(["osascript", "-", *argv], input=src, capture_output=True, text=True)
    if proc.returncode != 0:
        msg = proc.stderr.strip()
        if "-1712" in msg:
            msg = "Reminders did not answer in time. The change may still have gone through: check before repeating it."
        raise SystemExit(f"Reminders: {msg}")
    return proc.stdout.rstrip("\n")


# EventKit from JavaScript for Automation: nothing to compile. Prints "NOACCESS" when it may not.
EVENTKIT_JS = r"""
ObjC.import('EventKit');
function run(argv) {
  const a = JSON.parse(argv[0]), E = $.EKEventStore;
  if (E.authorizationStatusForEntityType(1) != 3) return 'NOACCESS';
  const store = $.EKEventStore.alloc.init, err = Ref();
  let r;
  if (a.op == 'create') {
    const cal = a.list ? store.calendarWithIdentifier(a.list) : store.defaultCalendarForNewReminders;
    if (cal.isNil()) throw new Error('that list is not available');
    r = $.EKReminder.reminderWithEventStore(store);
    r.calendar = cal; r.title = a.title; r.priority = a.priority;
    if (a.body) r.notes = a.body;
    if (a.due) {
      const c = $.NSDateComponents.alloc.init;
      c.calendar = $.NSCalendar.currentCalendar;
      c.year = a.due[0]; c.month = a.due[1]; c.day = a.due[2];
      if (a.due.length > 3) {
        c.timeZone = $.NSTimeZone.localTimeZone;      // without it the time floats, and shifts
        c.hour = a.due[3]; c.minute = a.due[4];
        r.addAlarm($.EKAlarm.alarmWithAbsoluteDate(c.date));
      }
      r.dueDateComponents = c;
    }
  } else {
    r = store.calendarItemWithIdentifier(a.id);
    if (r.isNil()) throw new Error('that reminder is not available');
    r.completed = a.done;
  }
  if (!store.saveReminderCommitError(r, true, err)) throw new Error(ObjC.unwrap(err[0].localizedDescription));
  return JSON.stringify({id: ObjC.unwrap(r.calendarItemIdentifier), list: ObjC.unwrap(r.calendar.title), done: !!r.completed});
}
"""


def eventkit(**what) -> dict | None:
    """Make the change through EventKit. None: no permission, use AppleScript instead."""
    proc = subprocess.run(["osascript", "-l", "JavaScript", "-", json.dumps(what)],
                          input=EVENTKIT_JS, capture_output=True, text=True, timeout=60)
    if proc.returncode != 0:
        raise SystemExit(f"Reminders: {proc.stderr.strip()}")
    out = proc.stdout.strip()
    return None if out == "NOACCESS" else json.loads(out)


FLAG_AS = """
on run argv
    with timeout of 180 seconds
        tell application "Reminders" to set flagged of reminder id ("x-apple-reminder://" & item 1 of argv) to true
    end timeout
end run
"""

CREATE_AS = """
on run argv
    set {theTitle, theBody, listId, dueKind, y, mo, d, secs, prio, flag} to argv
    with timeout of 180 seconds
        tell application "Reminders"
            if listId is "" then
                set L to default list
            else
                set L to list id listId
            end if
            set props to {name:theTitle, priority:(prio as integer), flagged:(flag is "1")}
            if theBody is not "" then set props to props & {body:theBody}
            if dueKind is not "" then
                set w to current date
                set day of w to 1
                set year of w to (y as integer)
                set month of w to (mo as integer)
                set day of w to (d as integer)
                set time of w to (secs as integer)
                if dueKind is "day" then
                    set props to props & {allday due date:w}
                else
                    set props to props & {due date:w, remind me date:w}
                end if
            end if
            set r to make new reminder at end of L with properties props
            return (id of r) & (ASCII character 31) & (name of L)
        end tell
    end timeout
end run
"""

COMPLETE_AS = """
on run argv
    set {theId, flag} to argv
    with timeout of 180 seconds
        tell application "Reminders"
            set r to reminder id ("x-apple-reminder://" & theId)
            set completed of r to (flag is "1")
            return (completed of r) as text
        end tell
    end timeout
end run
"""


def cmd_create(args) -> int:
    title = args.title.strip()
    if not title:
        raise SystemExit("A reminder needs a title.")
    target = pick_list(store_lists(), args.list) if args.list else None
    due = parse_due(args.due) if args.due else None
    when = ""
    if due:
        when = due[0].strftime("%Y-%m-%d" if due[1] else "%Y-%m-%d %H:%M")
    if args.dry_run:
        print(f"Would create in {target['name'] if target else 'the default list'}: {title}"
              + (f" (due {when})" if when else ""))
        return 0
    d = due[0] if due else datetime(2000, 1, 1)
    parts = [d.year, d.month, d.day] + ([] if due and due[1] else [d.hour, d.minute])
    got = eventkit(op="create", title=title, body=args.body or "", list=target["id"] if target else "",
                   priority=PRIORITY[args.priority], due=parts if due else None)
    if got:
        rid, lname = got["id"], got["list"]
        if args.flagged:        # EventKit has no flag
            run_reminders(FLAG_AS, [rid])
    else:
        out = run_reminders(CREATE_AS, [
            title, args.body or "", target["id"] if target else "",
            "" if not due else "day" if due[1] else "time",
            str(d.year), str(d.month), str(d.day), str(d.hour * 3600 + d.minute * 60),
            str(PRIORITY[args.priority]), "1" if args.flagged else "0"])
        rid, _, lname = out.partition(US)
        rid = rid.split("://")[-1]
    if args.json:
        print(json.dumps({"id": rid, "title": title, "list": lname, "due": when}, ensure_ascii=False))
    else:
        print(f"Created in {lname}: {title}" + (f" (due {when})" if when else "") + f"  [{rid[:8]}]")
    return 0


def cmd_complete(args) -> int:
    r = pick_reminder(store_reminders(completed=args.undo), args.selector, args.list)
    label = f"{r['list']}: {r['name']}  [{r['id'][:8]}]"
    if args.dry_run:
        print(("Would reopen " if args.undo else "Would complete ") + label)
        return 0
    got = eventkit(op="complete", id=r["id"], done=not args.undo)
    done = got["done"] if got else run_reminders(COMPLETE_AS, [r["id"], "0" if args.undo else "1"]) == "true"
    if done == args.undo:
        # A repeating reminder can stay open and move on to its next date.
        print(f"Sent, but Reminders still shows it as {'done' if done else 'open'}: {label}", file=sys.stderr)
        return 1
    print(("Reopened " if args.undo else "Completed ") + label)
    return 0


def main() -> int:
    p = argparse.ArgumentParser(prog=os.environ.get("REMINDERS_CMD", "reminders-exporter"))
    sub = p.add_subparsers(dest="cmd", required=True)

    sp = sub.add_parser("lists", help="List all Reminders lists")
    sp.set_defaults(func=cmd_lists)

    sp = sub.add_parser("export", help="Export reminders to vault")
    sp.add_argument("--lists", help="Comma-separated list names")
    sp.add_argument("--all", action="store_true", help="Export every list")
    sp.add_argument("--force", action="store_true", help="Re-export unchanged reminders")
    sp.add_argument("--include-completed", action="store_true", help="Include completed reminders")
    sp.set_defaults(func=cmd_export)

    sp = sub.add_parser("status", help="Show last run and per-list counts")
    sp.set_defaults(func=cmd_status)

    sp = sub.add_parser("create", help="Create a reminder")
    sp.add_argument("title")
    sp.add_argument("--list", help="List name (default: Reminders' default list)")
    sp.add_argument("--due", help="YYYY-MM-DD, today, tomorrow or +3d, optionally with HH:MM (a time also alerts)")
    sp.add_argument("--body", help="Notes text")
    sp.add_argument("--priority", choices=list(PRIORITY), default="none")
    sp.add_argument("--flagged", action="store_true")
    sp.add_argument("--dry-run", action="store_true", help="Say what would happen, change nothing")
    sp.add_argument("--json", action="store_true")
    sp.set_defaults(func=cmd_create)

    sp = sub.add_parser("complete", help="Mark one reminder done")
    sp.add_argument("selector", help="Id, id prefix (8+), exact title, or part of a title; must match one")
    sp.add_argument("--list", help="Only look in this list")
    sp.add_argument("--undo", action="store_true", help="Reopen a completed reminder instead")
    sp.add_argument("--dry-run", action="store_true", help="Say what would happen, change nothing")
    sp.set_defaults(func=cmd_complete)

    args = p.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
