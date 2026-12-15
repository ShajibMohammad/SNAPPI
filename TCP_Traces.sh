#!/bin/bash

URL="$1"
OUT="$2"
VENV="$3"

TCP_TOOL=$(which tcpstates-bpfcc || which tcpstates)

if [ -z "$TCP_TOOL" ]; then
    echo "? tcpstates not found"
    exit 1
fi

# =========================
# 1. START TCP TRACER
# =========================
stdbuf -oL -eL setsid $TCP_TOOL -T -w > "$OUT" 2>&1 &
TPID=$!

sleep 5

# =========================
# 2. PREPARE BUILD ENV
# =========================
sudo -u pi "$VENV/bin/pip" install -U pip setuptools wheel >/dev/null 2>&1 || true

# =========================
# 3. INSTALL PACKAGE
# =========================
sudo -u pi "$VENV/bin/pip" install --no-cache-dir --no-binary :all: "$URL" > "$OUT.install" 2>&1 || true

# =========================
# 4. FIND MODULES
# =========================
MODULES=$(find "$VENV/lib" -name "top_level.txt" 2>/dev/null | grep -vE "(pip|setuptools|wheel).*\.dist-info" | xargs cat 2>/dev/null | grep -v "^_" | sort | uniq)

if [ -z "$MODULES" ]; then
    MODULES=$(basename "$URL")
    MODULES=$(echo "$MODULES" | sed 's/\.tar\.gz//;s/\.zip//;s/\.whl//')
    MODULES=$(echo "$MODULES" | sed 's/[0-9].*//')
    MODULES=$(echo "$MODULES" | sed 's/-/_/g')
fi

# =========================
# 5. EXECUTION
# =========================
PY_PIDS=""

for MOD in $MODULES; do
    sudo -u pi "$VENV/bin/python3" - <<EOF >> "$OUT.run" 2>&1 &
import importlib, subprocess, sys

try:
    m = importlib.import_module("$MOD")
    dir(m)
    try:
        subprocess.run([sys.executable, "-m", "$MOD"], timeout=5)
    except:
        pass
except Exception as e:
    print("IMPORT_FAIL:", e)
EOF

    PY_PIDS="$PY_PIDS $!"
done

# =========================
# 6. MONITOR
# =========================
sleep 120

# =========================
# 7. CLEANUP
# =========================
for PID in $PY_PIDS; do
    kill -9 $PID 2>/dev/null || true
done

PGID=$(ps -o pgid= "$TPID" | tr -d ' ')
if [ -n "$PGID" ]; then
    kill -SIGINT -"$PGID" 2>/dev/null || true
fi

sleep 3

# =========================
# 8. VALIDATION
# =========================
if [ ! -s "$OUT" ]; then
    echo "?? No TCP data captured" >> "$OUT"
fi
