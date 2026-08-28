#!/usr/bin/env bash
# Idempotently initialise and start a per-user MariaDB instance for the blog.
#
# The server runs as the current (ubuntu) user with a data directory under the
# home directory, so it needs no root/systemd. It listens on 127.0.0.1:3306 and
# also exposes a unix socket for administrative access from the setup scripts.
set -euo pipefail

DATADIR="${BLOG_DB_DATADIR:-$HOME/.local/share/mariadb-blog}"
SOCKET="$DATADIR/mysqld.sock"
PIDFILE="$DATADIR/mysqld.pid"
LOG="$DATADIR/mysqld.log"

mkdir -p "$DATADIR"

# Initialise the data directory the first time only.
if [ ! -d "$DATADIR/mysql" ]; then
    echo "Initialising MariaDB data directory at $DATADIR"
    mariadb-install-db --no-defaults \
        --datadir="$DATADIR" \
        --auth-root-authentication-method=normal >/dev/null
fi

# Already up? Nothing to do.
if mysqladmin --no-defaults --socket="$SOCKET" ping >/dev/null 2>&1; then
    echo "MariaDB already running"
    exit 0
fi

echo "Starting MariaDB..."
nohup mariadbd --no-defaults \
    --datadir="$DATADIR" \
    --socket="$SOCKET" \
    --pid-file="$PIDFILE" \
    --bind-address=127.0.0.1 \
    --port=3306 \
    --character-set-server=utf8mb4 \
    --collation-server=utf8mb4_general_ci \
    >"$LOG" 2>&1 &

# Wait for readiness.
for _ in $(seq 1 60); do
    if mysqladmin --no-defaults --socket="$SOCKET" ping >/dev/null 2>&1; then
        echo "MariaDB is up (socket: $SOCKET, tcp: 127.0.0.1:3306)"
        exit 0
    fi
    sleep 1
done

echo "ERROR: MariaDB failed to start. Last log lines:" >&2
tail -n 50 "$LOG" >&2 || true
exit 1
