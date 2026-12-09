#!/usr/bin/env python3
"""
ORBITAL DARK — QML smoke test and offscreen still renderer.

    python3 build/qml-check.py <file.qml> [--size 1920x1080] [--grab out.png]
                               [--stage 2] [--wait 3.2]

Loads the file with the offscreen QPA plugin, reports every QML warning or
error, then (optionally) renders the scene after `--wait` seconds so the still
reflects the finished animation state. This is a lint + still-frame tool: the
real stage choreography is verified separately with ksplashqml.
"""

from __future__ import annotations

import argparse
import os
import sys

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PyQt6.QtCore import QTimer, QUrl  # noqa: E402
from PyQt6.QtGui import QGuiApplication  # noqa: E402
from PyQt6.QtQml import QQmlComponent, QQmlEngine  # noqa: E402
from PyQt6.QtQuick import QQuickView  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("qml")
    ap.add_argument("--size", default="1920x1080")
    ap.add_argument("--grab")
    ap.add_argument("--stage", type=int, default=None)
    ap.add_argument("--wait", type=float, default=3.2)
    ap.add_argument("--frames", default=None,
                    help="comma separated absolute capture times in seconds, "
                         "e.g. 0.4,0.9,1.4. Overrides --wait/--grab.")
    args = ap.parse_args()

    w, h = (int(v) for v in args.size.lower().split("x"))

    app = QGuiApplication(sys.argv)
    engine = QQmlEngine()
    view = QQuickView(engine, None)
    view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
    view.resize(w, h)
    view.setSource(QUrl.fromLocalFile(os.path.abspath(args.qml)))

    errors = list(view.errors())
    for err in errors:
        print(f"[QML] {err.toString()}")

    root = view.rootObject()
    if root is None:
        print("FAIL: root object was not created")
        return 1

    if args.stage is not None and root.metaObject().indexOfProperty("stage") >= 0:
        root.setProperty("stage", args.stage)

    view.show()

    def grab() -> None:
        if args.grab:
            img = view.grabWindow()
            ok = img.save(args.grab)
            print(f"grab: {args.grab} {img.width()}x{img.height()} saved={ok}")
        print("warnings/errors:", len(errors))
        app.quit()

    if args.frames:
        times = [float(v) for v in args.frames.split(",")]
        stem = os.path.splitext(args.grab or "frame.png")[0]

        def shot(i: int) -> None:
            if i >= len(times):
                print("warnings/errors:", len(errors))
                app.quit()
                return
            QTimer.singleShot(max(0, int(times[i] * 1000 - elapsed())), lambda: one(i))

        def one(i: int) -> None:
            img = view.grabWindow()
            path = f"{stem}-{times[i]:.2f}s.png"
            img.save(path)
            print(f"frame: {path}")
            shot(i + 1)

        def elapsed() -> float:
            from time import monotonic
            return (monotonic() - t0) * 1000.0

        from time import monotonic
        t0 = monotonic()
        shot(0)
    else:
        QTimer.singleShot(int(args.wait * 1000), grab)
    app.exec()
    return 0 if not errors else 2


if __name__ == "__main__":
    raise SystemExit(main())
