"""Check the single Windows HWND through startup and the duplicate-instance alert."""
import argparse
import ctypes as ct
from ctypes import wintypes as win
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import time


ROOT = Path(__file__).resolve().parents[2] / 'Build'
GODOT = ROOT / 'tools/godot-4.9-dev-1d0a6fe97-fp14/windows-editor/godot.windows.editor.x86_64.exe'
UI = ct.WinDLL('user32', use_last_error=True)
UI.FindWindowExW.argtypes = [win.HWND, win.HWND, win.LPCWSTR, win.LPCWSTR]
UI.FindWindowExW.restype = win.HWND
UI.GetWindowThreadProcessId.argtypes = [win.HWND, ct.POINTER(win.DWORD)]
UI.GetDlgItemTextW.argtypes = [win.HWND, ct.c_int, win.LPWSTR, ct.c_int]
UI.IsWindowVisible.argtypes = [win.HWND]
UI.GetWindowLongW.argtypes = [win.HWND, ct.c_int]
UI.GetWindowLongW.restype = win.LONG
UI.PostMessageW.argtypes = [win.HWND, win.UINT, win.WPARAM, win.LPARAM]
GWL_EXSTYLE = -20
WS_EX_TOPMOST = 0x00000008


def windows(proc, kind, title=None):
    hwnd = None
    pid = win.DWORD()
    while hwnd := UI.FindWindowExW(None, hwnd, kind, title):
        UI.GetWindowThreadProcessId(hwnd, ct.byref(pid))
        if pid.value == proc.pid and proc.poll() is None and UI.IsWindowVisible(hwnd):
            yield hwnd


def window(proc, kind, title=None):
    return next(windows(proc, kind, title), None)


def check_game_window(proc, expected, stage, *, topmost):
    handles = list(windows(proc, 'Engine'))
    if handles != [expected]:
        raise RuntimeError(f'{stage}: expected only HWND {expected}, found {handles}')
    pinned = bool(UI.GetWindowLongW(expected, GWL_EXSTYLE) & WS_EX_TOPMOST)
    if topmost is not None and pinned != topmost:
        raise RuntimeError(f'{stage}: expected WS_EX_TOPMOST={topmost}, found {pinned}')


def wait_for(proc, check, description, timeout=45):
    end = time.monotonic() + timeout
    while proc.poll() is None and time.monotonic() < end:
        if result := check():
            return result
        time.sleep(.05)
    raise RuntimeError(f'Expected {description} for PID {proc.pid}, exit={proc.poll()}')


def exercise(tmp, player):
    command = [player.resolve()] if player else [GODOT, '--path', ROOT / 'floor-protocol']
    profile, cache = tmp / 'profile', tmp / 'cache'
    profile.mkdir()
    cache.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith(('FLOOR_', 'FIVE_DAY_'))}
    env.update(APPDATA=str(profile), LOCALAPPDATA=str(cache), TEMP=str(cache), TMP=str(cache))
    jobs = {}

    def launch(name):
        log = tmp / (name + '.log')
        args = [*command, '--log-file', str(log), '--rendering-method', 'gl_compatibility',
                '--audio-driver', 'Dummy', '--max-fps', '60', '--unfocusable', '--position', '-12000,-12000']
        with log.with_suffix('.out').open('wb') as stream:
            proc = subprocess.Popen(args, env=env, stdout=stream, stderr=subprocess.STDOUT)
        jobs[proc] = log.with_suffix('.out')
        return proc

    def duplicate(proc, close_box=False):
        dialog = wait_for(proc, lambda: window(proc, '#32770', '本层须知'), 'duplicate alert')
        text = ct.create_unicode_buffer(256)
        UI.GetDlgItemTextW(dialog, 0xffff, text, len(text))
        if '已在运行' not in text.value or '不能重复启动' not in text.value:
            raise RuntimeError(f'Unexpected message: {text.value!r}')
        target = dialog if close_box else UI.FindWindowExW(dialog, None, 'Button', None)
        if not target or not UI.PostMessageW(target, 0x10 if close_box else 0xf5, 0, 0):  # WM_CLOSE / BM_CLICK
            raise ct.WinError(ct.get_last_error())
        if proc.wait(20) != 0:
            raise RuntimeError('Duplicate did not exit cleanly after dismissal')
        if b'FLOOR_PROTOCOL_READY' in jobs[proc].read_bytes():
            raise RuntimeError('Duplicate reached gameplay initialization')
        print(text.value, flush=True)

    def splash(proc):
        # Godot adds a suffix to the main window in editor builds.
        return window(proc, 'Engine', '本层须知') or window(proc, 'Engine', '本层须知 (DEBUG)')

    def close(proc):
        hwnd = window(proc, 'Engine')
        if not hwnd or not UI.PostMessageW(hwnd, 0x10, 0, 0) or proc.wait(90) != 0:  # WM_CLOSE
            raise RuntimeError('Game did not close cleanly')

    try:
        first = launch('first')
        hwnd = wait_for(first, lambda: splash(first), 'loading window')
        # The offscreen editor probe is unfocusable. Check its interactive
        # counterpart in qa_registry_entry.gd with --desktop-preload.
        check_game_window(first, hwnd, 'preload', topmost=True if player else None)
        duplicate(launch('during-boot'))
        wait_for(first, lambda: b'FLOOR_PROTOCOL_READY' in jobs[first].read_bytes() and not splash(first),
                 'menu after preload', 180)
        check_game_window(first, hwnd, 'menu', topmost=False)
        print(f'PASS: preload and menu share one visible HWND {hwnd}', flush=True)
        duplicate(launch('in-menu'), close_box=True)
        close(first)
        a, b = launch('race-a'), launch('race-b')
        winner = wait_for(a, lambda: next((p for p in (a, b) if splash(p)), None), 'one loading window')
        duplicate(b if winner is a else a)
        winner.kill()
        winner.wait(15)
        recovered = launch('recovered')
        wait_for(recovered, lambda: splash(recovered), 'restart after forced exit')
        close(recovered)
        print('PASS: duplicate during boot and in menu; simultaneous launches; normal and forced exit recovery')
    except Exception:
        for proc, output in jobs.items():
            print(proc.pid, 'dialog:', window(proc, '#32770'), 'game:', window(proc, 'Engine'),
                  output.read_text(encoding='utf8', errors='replace')[-1000:])
        raise
    finally:
        for proc in jobs:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--player', type=Path, help='Optional unpacked FloorProtocol.exe')
    player = parser.parse_args().player
    with TemporaryDirectory(prefix='floor-instance-') as folder:
        exercise(Path(folder), player)
