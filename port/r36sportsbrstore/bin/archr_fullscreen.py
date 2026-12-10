#!/usr/bin/env python3
"""Request fullscreen only for the current store's own Sway window.

No global rules, display mode changes, focus commands or firmware edits.
"""
import json
import subprocess
import sys
import time
from pathlib import Path

TITLES = {"R36S PORTS BR STORE", "R36S PORTS BR STORE EXPERIMENTAL"}


def process_identity(pid):
    try:
        fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
        return None if fields[0] == "Z" else fields[19]
    except (OSError, IndexError):
        return None


def windows(tree, pid):
    found = []
    stack = [tree]
    while stack:
        node = stack.pop()
        if not isinstance(node, dict):
            continue
        if (node.get("pid") == pid and node.get("type") in ("con", "floating_con")
                and (node.get("app_id") or node.get("window") is not None)
                and type(node.get("id")) is int and node["id"] > 0):
            found.append(node)
        for field in ("nodes", "floating_nodes"):
            children = node.get(field, [])
            if isinstance(children, list):
                stack.extend(children)
    named = [node for node in found if node.get("name") in TITLES]
    if len(named) == 1:
        return named[0]
    if not named and len(found) == 1:
        return found[0]
    return None


def request(*args):
    try:
        p = subprocess.run(["swaymsg", "-r", *args], capture_output=True,
                           text=True, timeout=2, check=False)
        if p.returncode == 0:
            return json.loads(p.stdout)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    return None


def ensure_fullscreen(pid, budget=20, clock=time.monotonic, pause=time.sleep,
                      identity=process_identity, query=request):
    original = identity(pid)
    if original is None:
        return "process_exited"
    deadline = clock() + budget
    issued = set()
    while clock() < deadline:
        if identity(pid) != original:
            return "process_exited"
        tree = query("-t", "get_tree")
        node = windows(tree, pid) if isinstance(tree, dict) else None
        if node is not None and identity(pid) == original:
            if node.get("fullscreen_mode") in (1, 2):
                return "confirmed"
            cid = node["id"]
            if cid not in issued and clock() < deadline:
                result = query(f"[con_id={cid}] fullscreen enable")
                if isinstance(result, list) and result and all(
                        isinstance(item, dict) and item.get("success") is True for item in result):
                    issued.add(cid)
                # Never infer success from the IPC return code alone.
                # Re-read get_tree on the next iteration.
        pause(0.4)
    return "not_confirmed"


def main():
    if len(sys.argv) != 2 or not sys.argv[1].isdigit() or int(sys.argv[1]) <= 1:
        return 2
    state = ensure_fullscreen(int(sys.argv[1]))
    print("[launcher] ArchR fullscreen: " + state, flush=True)
    # Fullscreen failure is diagnostic, not a reason to close the store.
    return 0


if __name__ == "__main__":
    sys.exit(main())
