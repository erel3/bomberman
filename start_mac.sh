#!/bin/bash
# macOS (Apple Silicon) version of start.sh.
# Requires: brew install cmake glfw gcc
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/strategies/mac"
mkdir -p "$OUT"

# Viewer: prebuilt binaries are Linux/Windows only, build it once.
# Bundled glfw does not configure with modern cmake, so Homebrew glfw is used.
if [ ! -x "$ROOT/rewind-viewer/build/rewindviewer" ]; then
  cmake -S "$ROOT/rewind-viewer" -B "$ROOT/rewind-viewer/build" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -Wno-dev \
    -DCMAKE_LIBRARY_PATH=/opt/homebrew/lib \
    -DCMAKE_CXX_FLAGS="-I/opt/homebrew/include" \
    -DCMAKE_EXE_LINKER_FLAGS="-L/opt/homebrew/lib"
  cmake --build "$ROOT/rewind-viewer/build" -j8 --target rewindviewer
fi

# Bots: drop x86-only lines, compile with GNU g++ (needs bits/stdc++.h and ext/pb_ds).
GXX=$(ls /opt/homebrew/bin/g++-* | sort -V | tail -1)
build_bot() {
  grep -v -E 'pragma GCC target|x86intrin' "$ROOT/bot/$1.cpp" > "$OUT/$1.cpp"
  "$GXX" -O2 -std=c++17 "$OUT/$1.cpp" -o "$OUT/$1"
}
build_bot bot_20.opt
build_bot bot_12.mika

# Viewer must run from rewind-viewer/ (it loads resources/ from the cwd).
# Started here -> the script exits when the viewer window is closed.
VIEWER_PID=
if ! nc -z 127.0.0.1 9111 2>/dev/null; then
  (cd "$ROOT/rewind-viewer" && exec ./build/rewindviewer) >/dev/null 2>&1 &
  VIEWER_PID=$!
  until nc -z 127.0.0.1 9111 2>/dev/null; do sleep 0.5; done
fi

python3 "$ROOT/rewind-client/main.py" -p "$OUT/bot_20.opt" 0 0 -p "$OUT/bot_12.mika" 12 10 -f file
# python3 "$ROOT/rewind-client/main.py" --replay ../games/<file>.gamelog

if [ -n "$VIEWER_PID" ]; then
  echo "Close the viewer window to exit."
  wait "$VIEWER_PID" || true
fi
