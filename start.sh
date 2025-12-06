#!/bin/sh

set -e

echo "run the migration"
echo $DB_SOURCE

echo "Checking migration directory:"
ls -la /app/db/migration
echo "Running migrations..."
/app/migrate -path /app/db/migration -database "$DB_SOURCE" -verbose up

echo "🌱 Seeding database..."
# Run the python script
python3 seed_data.py

echo "start the app"
exec "$@"