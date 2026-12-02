#!/usr/bin/env python3
"""Run a command under a pseudo terminal, for the L3 tag `tty` (TESTING.md 3.2).

Usage: ptyrun.py <answers file or -> <command> [args...]

stdin, stdout and stderr of the command are the terminal. The lines of the answers file are
written to the terminal as input. Echo is off, and a newline is not changed to CR LF, so the
output is the plain text of stdout and stderr in one stream. The exit code is the code of the command.
"""
import os
import pty
import select
import sys
import termios


def main():
    answers_file, command = sys.argv[1], sys.argv[2:]
    answers = b""
    if answers_file != "-" and os.path.exists(answers_file):
        with open(answers_file, "rb") as f:
            answers = f.read()
    # The child signals through this pipe when its terminal attributes are set.
    ready_r, ready_w = os.pipe()
    pid, fd = pty.fork()
    if pid == 0:
        os.close(ready_r)
        attrs = termios.tcgetattr(0)
        attrs[1] &= ~termios.OPOST
        attrs[3] &= ~termios.ECHO
        termios.tcsetattr(0, termios.TCSANOW, attrs)
        os.write(ready_w, b"x")
        os.close(ready_w)
        os.execvp(command[0], command)
    # Only the child sets the attributes. The parent must not touch the terminal
    # while the command writes: on macOS this can lose queued output.
    os.close(ready_w)
    os.read(ready_r, 1)
    os.close(ready_r)
    if answers:
        os.write(fd, answers)
    out = sys.stdout.buffer
    while True:
        ready, _, _ = select.select([fd], [], [], 60)
        if not ready:
            os.kill(pid, 9)
            break
        try:
            data = os.read(fd, 4096)
        except OSError:
            break
        if not data:
            break
        out.write(data)
        out.flush()
    _, status = os.waitpid(pid, 0)
    sys.exit(os.waitstatus_to_exitcode(status))


main()
