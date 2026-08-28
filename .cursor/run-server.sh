#!/usr/bin/env bash
# Long-running Django development server (declared as a terminal so its logs are
# visible and it can be restarted). Waits for MariaDB before starting.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

SOCKET="${BLOG_DB_DATADIR:-$HOME/.local/share/mariadb-blog}/mysqld.sock"
for _ in $(seq 1 60); do
    if mysqladmin --no-defaults --socket="$SOCKET" ping >/dev/null 2>&1; then
        break
    fi
    echo "Waiting for MariaDB..."
    sleep 1
done

exec .venv/bin/python manage.py runserver 0.0.0.0:8000
