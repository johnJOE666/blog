#!/usr/bin/env bash
# Repository bootstrap for the StormSha blog.
#
# Runs once after the source is checked out (and again if re-run, so every step
# is idempotent). It creates the Python 3.7 virtualenv, installs dependencies,
# starts MariaDB, and seeds the "blog" database from the bundled blog.sql dump.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

VENV="$REPO_ROOT/.venv"
PY="$VENV/bin/python"

# ---------------------------------------------------------------------------
# 1. Python virtualenv + dependencies
# ---------------------------------------------------------------------------
if [ ! -x "$PY" ]; then
    echo "Creating Python 3.7 virtualenv..."
    python3.7 -m venv "$VENV"
fi

# Django 1.11 and its 2018-era dependencies need an older pip/setuptools.
"$PY" -m pip install --upgrade "pip<24" "setuptools<60" wheel
"$PY" -m pip install -r requirements.txt

# ---------------------------------------------------------------------------
# 2. Database server + seed data
# ---------------------------------------------------------------------------
# Run as a subprocess (not sourced) so its "exit" does not stop this script.
"$REPO_ROOT/.cursor/mariadb.sh"
SOCKET="${BLOG_DB_DATADIR:-$HOME/.local/share/mariadb-blog}/mysqld.sock"
# blog.sql is UTF-8 but has no "SET NAMES", so force the client charset to
# utf8mb4; otherwise the import defaults to latin1 and mangles the Chinese text.
MYSQL=(mysql --no-defaults --default-character-set=utf8mb4 --socket="$SOCKET" -uroot)

echo "Ensuring database and user exist..."
"${MYSQL[@]}" <<'SQL'
CREATE DATABASE IF NOT EXISTS blog CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE USER IF NOT EXISTS 'blog'@'localhost' IDENTIFIED BY 'blog';
CREATE USER IF NOT EXISTS 'blog'@'127.0.0.1' IDENTIFIED BY 'blog';
GRANT ALL PRIVILEGES ON blog.* TO 'blog'@'localhost';
GRANT ALL PRIVILEGES ON blog.* TO 'blog'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

# Seed only if the database has not been populated yet.
SEEDED="$("${MYSQL[@]}" -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='blog' AND table_name='storm_article';")"
if [ "$SEEDED" = "0" ]; then
    echo "Importing blog.sql..."
    "${MYSQL[@]}" blog < blog.sql

    # The bundled dump predates a rename of the custom user app (oauth -> user)
    # and is a slightly older schema than the repository's migrations. Reconcile
    # both so the current code runs against the seed data.
    echo "Normalising imported schema..."
    "${MYSQL[@]}" blog <<'SQL'
SET FOREIGN_KEY_CHECKS=0;
RENAME TABLE oauth_ouser TO user_ouser;
RENAME TABLE oauth_ouser_groups TO user_ouser_groups;
RENAME TABLE oauth_ouser_user_permissions TO user_ouser_user_permissions;
UPDATE django_migrations SET app='user' WHERE app='oauth';
UPDATE django_content_type SET app_label='user' WHERE app_label='oauth';
-- storm_bigcategory.keywords exists in the migrations but not in the dump.
ALTER TABLE storm_bigcategory ADD COLUMN keywords longtext NULL;
UPDATE storm_bigcategory
   SET keywords='StormSha,静觅,网络,IT,技术,博客,Python'
 WHERE keywords IS NULL OR keywords='';
ALTER TABLE storm_bigcategory MODIFY keywords longtext NOT NULL;
SET FOREIGN_KEY_CHECKS=1;
SQL
else
    echo "Database already seeded; skipping import."
fi

# ---------------------------------------------------------------------------
# 3. Sync Django migration state
# ---------------------------------------------------------------------------
# The seed data already contains the full schema, so mark migrations as applied
# rather than re-running them. Harmless (no-op) on subsequent runs.
"$PY" manage.py migrate --fake --noinput

# NOTE: the repository ships a prebuilt Whoosh full-text index (whoosh_index/)
# that matches the bundled blog.sql seed data, so we do not rebuild it here.
# Some rows in the legacy dump contain non-UTF-8 bytes that make a full
# rebuild_index run fail; the committed index avoids that and search works.

echo "Install complete."
