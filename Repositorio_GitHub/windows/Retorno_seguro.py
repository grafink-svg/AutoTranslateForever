"""ATF 1.3.5: prepare incoming translations, then accept short-lived idle grants.

Uses the existing MIT bridge, translator, UI and clipboard helpers. No new
provider, key binding, memory access, or gameplay automation. The game must
publish an exact, currently visible grant before any keyboard delivery.
"""
import re
import threading
import time
from collections import OrderedDict

PREPARE = 11
GRANT = 12
TOKEN = re.compile(r"[0-9]+-[0-9]+\Z")
TTL = 90.0
LIMIT = 40
# Extra safeguard for common movement keys. Client-side speed/focus guards
# still apply for remapped movement. Do not send if any of these are held.
MOVEMENT = tuple(map(ord, "WASDQE")) + (0x25, 0x26, 0x27, 0x28, 0x20)


def install(ns):
    app_class = ns["App"]
    bridge = ns["bridge"]
    bridge.KINDS = tuple(bridge.KINDS) + (PREPARE, GRANT)
    original_frame = app_class._on_frame

    def init_state(app):
        if not hasattr(app, "_atf_results"):
            app._atf_results = OrderedDict()
            app._atf_result_lock = threading.Lock()
            app._atf_capture = None

    def prune(app):
        now = time.monotonic()
        for token, record in list(app._atf_results.items()):
            if now - record["time"] > TTL:
                app._atf_results.pop(token, None)
        while len(app._atf_results) >= LIMIT:
            app._atf_results.popitem(last=False)

    def prepare(app, payload):
        parts = payload.split("\n", 4)
        if len(parts) != 5:
            return
        token, lang, label, author, text = parts
        if not TOKEN.fullmatch(token) or not text.strip():
            return
        if lang not in ns["translator"].LANGUAGE_NAMES:
            # The original application's language map is authoritative.
            return
        init_state(app)
        with app._atf_result_lock:
            if token in app._atf_results:
                return
            prune(app)
            record = {"time": time.monotonic(), "result": None, "lang": lang}
            app._atf_results[token] = record

        def work():
            answer, error = None, None
            try:
                answer = app.translator.translate(text, lang)
                if not answer or not answer.strip():
                    raise ValueError("Traducción vacía")
                answer = " ".join(answer.splitlines()).strip()
            except Exception as exc:
                error = str(exc)
            with app._atf_result_lock:
                if app._atf_results.get(token) is not record:
                    return
                record["result"] = answer
                if error:
                    record["error"] = error
            # The original UI shows incoming messages without using the
            # keyboard. Retain the user's visibility preference; do not
            # activate the desktop window or open game chat.
            meta = "[" + label + "] " + author
            app.events.put(("done", lambda: app._show(
                text, answer, error, meta, False, None)))
        app._submit(work)

    def grant(app, frame):
        init_state(app)
        token = frame.text
        if not TOKEN.fullmatch(token):
            return
        with app._atf_result_lock:
            record = app._atf_results.get(token)
            if (not record or not record.get("result") or
                    time.monotonic() - record["time"] > TTL):
                return
            answer = record["result"]
        # Never queue a grant behind a provider request or outgoing send.
        if not app.delivery_lock.acquire(blocking=False):
            return
        try:
            hwnd = app.reader.hwnd
            if not hwnd or bridge.user32.GetForegroundWindow() != hwnd:
                return
            if app._atf_capture is None:
                app._atf_capture = bridge.Capture(bridge.WIDTH, bridge.HEIGHT)

            def still_granted():
                if bridge.user32.GetForegroundWindow() != hwnd:
                    return False
                if any(bridge.user32.GetAsyncKeyState(key) & 0x8000 for key in MOVEMENT):
                    return False
                origin = bridge.client_origin(hwnd)
                if not origin:
                    return False
                pixels = app._atf_capture.grab(*origin)
                current = bridge.decode(pixels) if pixels is not None else None
                return bool(current and current.kind == GRANT and
                            current.seq == frame.seq and current.text == token)

            if not still_granted():
                return
            # The receiver recognizes this separate, per-session marker.
            line = "[[TFA:" + token + "]]" + answer
            previous = ns["get_clipboard"]()
            if not ns["set_clipboard"](line):
                return
            own_sequence = bridge.user32.GetClipboardSequenceNumber()
            try:
                # The engine calls wanted immediately before submitting its
                # paste/Enter sequence. If the screen grant expired or the
                # player's movement/combat withdrew it, no typing is done.
                bridge.paste_and_enter(hwnd, lambda: still_granted() and
                    bridge.user32.GetClipboardSequenceNumber() == own_sequence)
            finally:
                # Restore text only when still ours; never overwrite a new
                # user clipboard value. Delayed restore gives the game a
                # short time to consume the paste.
                def restore():
                    try:
                        if (bridge.user32.GetClipboardSequenceNumber() == own_sequence
                                and ns["get_clipboard"]() == line):
                            ns["set_clipboard"](previous if previous is not None else "")
                    except Exception:
                        ns["logging"].exception("ATF clipboard restore")
                app.root.after(150, restore)
        except Exception:
            ns["logging"].exception("ATF safe return")
        finally:
            app.delivery_lock.release()

    def on_frame(app, frame):
        if frame.kind == PREPARE:
            prepare(app, frame.text)
        elif frame.kind == GRANT:
            grant(app, frame)
        else:
            original_frame(app, frame)

    app_class._on_frame = on_frame
