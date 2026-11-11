"""Runs a command in a pty and relays the terminal to it.

Typing "@" sends the child the SGR mouse report a terminal emits for a left
button press at column 24, row 3, in one write so crossterm
parses it as one event. Every other byte is forwarded unchanged.
"""
import fcntl, os, pty, select, struct, sys, termios, tty

CLICK = b"\x1b[<0;24;3M"

size = fcntl.ioctl(sys.stdin.fileno(), termios.TIOCGWINSZ, b"\0" * 8)
old = termios.tcgetattr(sys.stdin.fileno())
tty.setraw(sys.stdin.fileno())

pid, fd = pty.fork()
if pid == 0:
    fcntl.ioctl(sys.stdin.fileno(), termios.TIOCSWINSZ, size)
    os.execvp(sys.argv[1], sys.argv[1:])
try:
    while True:
        r, _, _ = select.select([sys.stdin.fileno(), fd], [], [])
        if fd in r:
            try:
                data = os.read(fd, 65536)
            except OSError:
                break
            if not data:
                break
            os.write(sys.stdout.fileno(), data)
        if sys.stdin.fileno() in r:
            data = os.read(sys.stdin.fileno(), 1024)
            if not data:
                break
            os.write(fd, data.replace(b"@", CLICK))
finally:
    termios.tcsetattr(sys.stdin.fileno(), termios.TCSADRAIN, old)
    os.waitpid(pid, 0)
