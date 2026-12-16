---
description: A bash prompt that is a live machine dashboard — battery, clock, disk free, memory used in GB + macOS memory-pressure level, path — pure Apple-shipped commands, zero installs, copy-paste recipe.
---
# The Bash Prompt as a Machine Dashboard (battery · disk · memory pressure)

> **Every time you press Return, your Mac tells you how it's doing.** No menu-bar app, no
> Activity Monitor window, no Homebrew, no third-party anything. Just the prompt you already
> look at a thousand times a day — turned into a live health readout.

This is what Esa's prompt looks like (2026-12-15):

```
[87%, charging, 2:14 left] [Tue Dec 15 23:42:42] [41230mb free/78% full] [mem 15.6/18GB used, 45% free, normal] [~/work/apple]
$
```

When the Mac starts to struggle, the prompt says so **before** the beachball does:

```
[mem 17.4/18GB used, 9% free, WARN] [~/work/apple]
$
```

## Why this is worth 2 minutes of your life

- **You already look at it.** A dashboard you have to open is a dashboard you forget. The prompt
  is the one place your eyes land after *every single command*.
- **It catches the slow-Mac problem early.** "Why is everything laggy?" is almost always memory
  pressure or a full disk. Here both are on screen *all the time* — you see `WARN` before the
  stall, not after (see [windowserver-watchdog-logout](windowserver-watchdog-logout.md) for what
  happens when you don't).
- **Battery truth without clicking the menu bar.** Colour-coded %: green > 65, yellow ≤ 65, red ≤ 20.
  Charging state colour-coded too. Time remaining when macOS knows it.
- **Zero installs, zero daemons.** Everything is `pmset`, `df`, `sysctl`, `vm_stat` — Apple-shipped
  tools that exist on every Mac. Works on macOS's stock bash 3.2.
- **Fast.** Memory pressure is two `sysctl` reads (kernel counters, microseconds) + one `vm_stat`.
  No `memory_pressure` command (that one is slow), no `top`.

## The memory segment, explained (the new part)

`[mem 15.6/18GB used, 45% free, normal]` — three numbers, three different questions:

| Piece | Source | Answers |
|---|---|---|
| `15.6/18GB used` | `vm_stat`: (anonymous − purgeable) + wired + compressed pages × page size; total from `hw.memsize` | *How much RAM is actually spoken for?* Same formula as Activity Monitor's "Memory Used". |
| `45% free` | `sysctl kern.memorystatus_level` | *How much can the kernel hand out right now?* — includes file cache it can drop instantly. Same number `memory_pressure` prints. |
| `normal` / `WARN` / `CRITICAL` | `sysctl kern.memorystatus_vm_pressure_level` (1 / 2 / 4) | *Is the Mac actually suffering?* This is Activity Monitor's green/yellow/red graph. |

**Teaching moment — why "used" can be high while "free" is also high:** macOS deliberately fills
spare RAM with file cache. That's *good* (fast re-opens) and it's instantly reclaimable, so it
counts as "free" but isn't "used". **High GB used is not a problem. The pressure word is the
verdict.** The whole memory segment is coloured by it: **grey** = normal (quiet,
stays out of the way), **yellow** = WARN, **red** = CRITICAL — you notice the colour change
without reading anything. (Caught live while writing this: the prompt went yellow at
`16.4/18GB used, 11% free, WARN`.) `normal` = relax, whatever the GB says. `WARN` = close something heavy (Safari tabs:
[`bin/safari-hogs`](../../bin/safari-hogs)). `CRITICAL` = you're swapping; act now.

## "But it says 37% free — why WARN?" (real case, 2026-12-15)

`[mem 14.7/18GB used, 37% free, WARN]` looks contradictory. It isn't. The kernel's verdict also
weighs things neither number shows:

```
sysctl vm.swapusage           -> used = 16534M of 17408M      (16 GB already pushed to disk)
vm_stat "stored in compressor" -> 3,124,000 pages ≈ 51 GB of data squeezed into ≈ 5.8 GB
vm_stat "Pages free"           -> 4,314 pages ≈ 70 MB actually empty
```

"% free" is an *estimate of what could be reclaimed*. The truth is: the Mac is holding ~51 GB of
stuff in 18 GB of RAM by compressing it and paging 16 GB out to SSD. That's working hard, so the
kernel says WARN, and it stays WARN (hysteresis) until the pressure really drops. **Trust the word,
not the percentage.** The fix is to close things (hundreds of Safari tabs, a stack of Electron
apps) — swap only shrinks as those processes exit.

### Why the word lags the numbers (real sequence, 2026-12-15 → 16)

```
23:50:59  mem 16.1/18GB used, 16% free, WARN     <- dropped low: kernel enters WARN
23:51:30  mem 14.7/18GB used, 37% free, WARN     <- recovered, but still WARN
23:52:26  mem 15.3/18GB used, 28% free, WARN
08:05:29  mem 15.1/18GB used, 29% free, normal   <- calm for hours: back to normal
```

The level is a **state with hysteresis**, not a reading. Dropping to WARN is quick; returning to
normal needs free memory to stay comfortably high *for a while* with paging quieted down. That's
deliberate: otherwise apps would get "free memory!" / "low memory!" flapping every few seconds.
So the same 29% can be WARN on the way down and normal hours later. **GB used barely matters** to
the verdict — it's how hard the kernel is working (swapping, compressing) and for how long.

## The recipe — paste into `~/.bash_profile`

```bash
## ---- battery ----
__batt_yellow=$(tput setaf 184); __batt_green=$(tput setaf 120)
__batt_red=$(tput setaf 160);    __batt_reset="$(tput init)"

function __batt_state() {
  bstate=$(pmset -g batt | awk '/charging|discharging|charged/ {print $4}' | cut -f1 -d';')
  case "$bstate" in
    charged)     echo "$__batt_green$bstate$__batt_reset" ;;
    charging)    echo "$__batt_yellow$bstate$__batt_reset" ;;
    discharging) echo "$__batt_red$bstate$__batt_reset" ;;
    *)           echo $bstate ;;
  esac
}
function __batt_pct() {
  bpct=$(pmset -g batt | egrep '([0-9]+)%.*' -o | cut -f1 -d';'); bpct=${bpct%?}
  case 1 in
    $(($bpct <= 20))) echo "$__batt_red$bpct%$__batt_reset" ;;
    $(($bpct <= 65))) echo "$__batt_yellow$bpct%$__batt_reset" ;;
    *)                echo "$__batt_green$bpct%$__batt_reset" ;;
  esac
}
function __batt_time() {
  btime=$(pmset -g batt | grep -Eo '([0-9][0-9]|[0-9]):[0-5][0-9]')
  if pmset -g batt | grep -q estimate; then echo ", estimating"
  elif [[ "$btime" != "0:00" && -n "$btime" ]]; then echo ", $btime left"; fi
}

## ---- disk (of the current directory's volume) ----
function __diskspace2()  { df -Pm . | sed 1d | awk '{ print $4 }'; }
function __diskpercent() { df -Pm . | sed 1d | awk '{ print $5 }'; }

## ---- memory: GB used + % free + macOS pressure level ----
function __mempressure() {
  local free lvl col used total
  free=$(sysctl -n kern.memorystatus_level 2>/dev/null)
  case $(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null) in
    1) lvl=normal;   col=$(tput setaf 245) ;;  # grey
    2) lvl=WARN;     col=$(tput setaf 220) ;;  # yellow
    4) lvl=CRITICAL; col=$(tput setaf 196) ;;  # red
    *) lvl=?;        col="" ;;
  esac
  total=$(sysctl -n hw.memsize 2>/dev/null)
  # used = app (anonymous - purgeable) + wired + compressed  (Activity Monitor "Memory Used")
  used=$(vm_stat | awk -v t="$total" '
    /page size of/ {ps=$8} /Anonymous pages/ {a=$3} /Pages purgeable/ {p=$3}
    /Pages wired down/ {w=$4} /occupied by compressor/ {c=$5}
    END {printf "%.1f/%.0fGB", (a-p+w+c)*ps/1073741824, t/1073741824}')
  # \001 \002 = tell readline the colour codes take no width
    printf "\001%s\002mem %s used, %s%% free, %s\001%s\002" "$col" "$used" "$free" "$lvl" "$(tput sgr0)"
}

## ---- the prompt: dashboard line, then a clean "$" line to type on ----
export PS1="[\$(__batt_pct), \$(__batt_state)\$(__batt_time)] [\d \t] [\$(__diskspace2)mb free/\$(__diskpercent) full] [\$(__mempressure)] [\[\033[1;94m\]\w\[\033[0m\]] \n$ "
```

Then `source ~/.bash_profile` (or open a new tab). Done.

## Rules that make it work (learned the hard way)

1. **Escape the `$` in `\$(…)` inside PS1.** Unescaped, the function runs *once* when the profile
   loads and the prompt freezes at that value forever. Escaped, it re-runs on every prompt.
2. **Wrap colour codes in `\[ \]`** (in PS1 itself) or `\001 … \002` (inside a function's output, as `__mempressure` does) or bash miscounts the prompt width and line-editing goes wrong
   on long commands.
3. **Two lines.** Dashboard on line one, `$` alone on line two — your typed command always starts
   at column 3 no matter how long the dashboard gets.
4. **Only cheap commands in a prompt.** It runs after *every* command. `sysctl`/`vm_stat`/`df`/`pmset`
   are milliseconds. Never put `memory_pressure`, `top`, `system_profiler` or anything networked here.
5. **Back up first:** `/bin/cp ~/.bash_profile ~/.bash_profile.bak` (plain `cp` is aliased to
   `cp -i` on many setups and will prompt).

## Extend it

The pattern is: **one tiny function per fact, one `[\$(fn)]` slot in PS1.** Ideas in the same spirit:
git branch (the commented-out `parse_git_branch` variant), Wi-Fi network (`ipconfig getsummary en0`),
thermal state (`pmset -g therm`), swap used (`sysctl vm.swapusage`).

Related: [windowserver-watchdog-logout](windowserver-watchdog-logout.md) (what a memory stall looks
like when it lands), [safari-tab-power](safari-tab-power.md) (the usual culprit when pressure goes to WARN).
