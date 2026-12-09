"""Records the hot_reload_app demo with asciinema, for the page's players.

Usage: python3 -I record.py <demo folder> <output .cast>

Runs `termoxide run --no-persist` under `asciinema rec`, in a pseudo-terminal
of a fixed size, and types on a schedule that starts once the app shows:
h, i, then a left click on the third line, then q. The cast is then cut to
the app alone: the build output before it and the shell after it go, and the
times start at zero. One cast serves both themes, since the page sets the
colours.
"""
import fcntl, json, os, pty, re, select, struct, sys, termios, time

COLS, ROWS = 72, 5
ENTER, LEAVE = "\x1b[?1049h", "\x1b[?1049l"  # alternate screen, used by the app
# Seconds after the app shows. The click is the SGR mouse report a terminal
# sends for a left button press at column 24, row 3, in one write so that
# crossterm reads it as one event.
SCHEDULE = [(2.0, b"h"), (2.6, b"i"), (3.4, b"\x1b[<0;24;3M"), (5.0, b"q")]
# Give up when the app has not shown by then (first build included).
TIMEOUT = 600

demo, output = sys.argv[1], sys.argv[2]
raw = output + ".raw"

pid, fd = pty.fork()
if pid == 0:
    os.chdir(demo)
    os.execvp("asciinema", ["asciinema", "rec", "--overwrite", "-q", "-c", "termoxide run --no-persist", raw])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))

start, shown, seen = time.monotonic(), None, b""
schedule = list(SCHEDULE)
while True:
    now = time.monotonic()
    if shown is None and now - start > TIMEOUT:
        os.kill(pid, 15)
        sys.exit(f"The app did not show within {TIMEOUT} s.")
    while shown is not None and schedule and now - shown >= schedule[0][0]:
        os.write(fd, schedule.pop(0)[1])
    ready, _, _ = select.select([fd], [], [], 0.02)
    if fd not in ready:
        continue
    try:
        data = os.read(fd, 65536)
    except OSError:
        break
    if not data:
        break
    if shown is None:
        seen = seen[-16:] + data
        if ENTER.encode() in seen:
            shown = time.monotonic()
_, status = os.waitpid(pid, 0)
code = os.waitstatus_to_exitcode(status)
if code < 0:
    sys.exit(f"asciinema rec was stopped by signal {-code}.")
if code != 0:
    sys.exit(f"asciinema rec exited with code {code}.")

# Cut the cast to the app: from the event that enters the alternate screen to
# the one that leaves it, both cut at the sequence itself.
with open(raw) as f:
    header = json.loads(f.readline())
    events = [json.loads(line) for line in f if line.strip()]
os.remove(raw)
first = next((i for i, e in enumerate(events) if e[1] == "o" and ENTER in e[2]), None)
if first is None:
    sys.exit("The recording never enters the alternate screen: the app did not start.")
last = next((i for i, e in enumerate(events) if i >= first and e[1] == "o" and LEAVE in e[2]), None)
if last is None:
    sys.exit("The recording never leaves the alternate screen: the app did not quit on q.")
kept = [e for e in events[first : last + 1] if e[1] == "o"]
kept[0][2] = kept[0][2][kept[0][2].index(ENTER) :]
kept[-1][2] = kept[-1][2][: kept[-1][2].index(LEAVE)]
offset = kept[0][0]
# Progress reports cargo sends to the terminal (OSC 9;4) mean nothing here.
progress = re.compile(r"\x1b\]9;4;[^\x07\x1b]*(\x07|\x1b\\)")
with open(output, "w") as f:
    # No timestamp, command or environment: only what the player needs.
    f.write(json.dumps({"version": header["version"], "width": COLS, "height": ROWS}) + "\n")
    for t, kind, text in kept:
        text = progress.sub("", text)
        if text:
            f.write(json.dumps([round(t - offset, 6), kind, text]) + "\n")
