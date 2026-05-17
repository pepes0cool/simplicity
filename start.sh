#!/bin/sh

set -e

if [ -z "$DB_SOURCE" ]; then
  echo "Error: DB_SOURCE environment variable is not set."
  exit 1
fi

echo "Checking migration directory:"
ls -la /app/db/migration

if [ "${RUN_DB_MIGRATIONS:-true}" = "true" ]; then
  echo "Running database migrations..."
  /app/migrate -path /app/db/migration -database "$DB_SOURCE" -verbose up
fi

if [ "${ENABLE_STARTUP_SEED:-true}" = "true" ]; then
  echo "Seeding database and catalog data..."
  python3 seed_data.py
fi

echo "Starting API server..."
exec "$@"
