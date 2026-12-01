"""Check the installed IDE's actual terminal output, including a modal."""

import errno
import fcntl
import os
from pathlib import Path
import pty
import re
import select
import signal
import struct
import sys
import tempfile
import termios
import time


def read_available(fd):
    if not select.select([fd], [], [], 0.05)[0]:
        return None
    try:
        return os.read(fd, 65536)
    except OSError as error:
        if error.errno == errno.EIO:
            return b''
        raise


def capture(launcher, directory):
    shell = directory / 'shell'
    shell.write_text("#!/bin/sh\nprintf 'TCODE_PTY_BACKGROUND\\r\\n'\nwhile IFS= read -r line; do :; done\n")
    shell.chmod(0o700)
    pid, fd = pty.fork()
    if pid == 0:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack('HHHH', 36, 120, 0, 0))
        env = {**os.environ, 'OPENWORK_SHELL': str(shell), 'OPENWORK_AUTOCOMPLETE': '0',
               'TERM': 'xterm-256color', 'COLORTERM': 'truecolor'}
        os.execve(launcher, [launcher, str(directory)], env)

    output = bytearray()
    answered_colors = False
    opened_menu = False
    try:
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            chunk = read_available(fd)
            if chunk == b'':
                break
            if chunk:
                output.extend(chunk)
            if not answered_colors and b'\x1b]11;?' in output:
                # Model a host terminal with a dark blue default background.
                os.write(fd, b'\x1b]10;rgb:eeee/ffff/dddd\x1b\\\x1b]11;rgb:1111/3333/5555\x1b\\\x1b[?1;2c')
                answered_colors = True
            if not opened_menu and b'TCODE_PTY_BACKGROUND' in output:
                os.write(fd, b'\x1bOP')  # F1
                opened_menu = True
            if opened_menu and b'Commands' in output:
                os.kill(pid, signal.SIGTERM)
                deadline = time.monotonic() + 1
                while time.monotonic() < deadline:
                    chunk = read_available(fd)
                    if chunk == b'':
                        break
                    if chunk:
                        output.extend(chunk)
                return bytes(output)
        raise AssertionError(f'IDE did not draw the terminal and menu: {bytes(output[-500:])!r}')
    finally:
        os.close(fd)
        try:
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        os.waitpid(pid, 0)


def background_codes(output):
    for sgr in re.findall(rb'\x1b\[([0-9:;]*)m', output):
        params = sgr.split(b';')
        index = 0
        while index < len(params):
            param = params[index]
            code = int(param.split(b':', 1)[0] or b'0')
            if 40 <= code <= 49 or 100 <= code <= 107:
                yield code
            index += 1
            # Skip RGB channels or a palette index in an extended SGR color.
            if code in (38, 48, 58) and b':' not in param and index < len(params):
                index += {b'2': 4, b'5': 2}.get(params[index], 1)


def main():
    with tempfile.TemporaryDirectory(prefix='tcode-pty-background-') as directory:
        output = capture(sys.argv[1], Path(directory))

    backgrounds = set(background_codes(output))
    assert backgrounds == {49}, f'IDE emitted fixed background colors: {backgrounds}'
    for payload in re.findall(rb'\x1b\]([^\x07\x1b]*)(?:\x07|\x1b\\)', output):
        if payload.split(b';', 1)[0] in (b'11', b'111'):
            assert payload == b'11;?', f'IDE changed the host terminal background: {payload!r}'
    print('Installed IDE uses terminal-default backgrounds in live PTY output')


if __name__ == '__main__':
    main()
