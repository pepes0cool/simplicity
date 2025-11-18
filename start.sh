#!/bin/sh

set -e

echo "run the migration"
echo $DB_SOURCE

echo "Checking migration directory:"
ls -la /app/db/migration
echo "Running migrations..."
/app/migrate -path /app/db/migration -database "$DB_SOURCE" -verbose up

echo "start the app"
exec "$@"