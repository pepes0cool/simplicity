#!/bin/sh

set -e

if [ "${RUN_DB_MIGRATIONS:-true}" = "true" ]; then
  echo "Running database migrations..."
  /app/migrate -path /app/db/migration -database "$DB_SOURCE" -verbose up
fi

if [ "${ENABLE_STARTUP_SEED:-false}" = "true" ]; then
  echo "Seeding catalog data..."
  python3 seed_data.py
fi

echo "Starting API server..."
exec "$@"
