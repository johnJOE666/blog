#!/usr/bin/env bash
# Per-boot startup: make sure the database server is running before the Django
# development server (declared in environment.json "terminals") starts.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$REPO_ROOT/.cursor/mariadb.sh"
