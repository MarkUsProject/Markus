#!/usr/bin/env bash
# Copies the databases from the Postgres 17 "postgres" volume into the Postgres 18 "postgres_data" volume, using
# pg_dumpall and psql. Run it from the repository root, before starting the other services:
#   .dockerfiles/upgrade-postgres.sh
# For the production setup, run it with COMPOSE_FILE=compose-prod.yaml. The old volume is kept: remove it with
# "docker volume rm <name>" (the name is printed at the end) once everything works.
set -euo pipefail

project=$(docker compose config | sed -n 's/^name: //p')
old_volume="${project}_postgres"
old_container="${project}-postgres-17-upgrade"

if ! docker volume inspect "$old_volume" > /dev/null 2>&1; then
  echo "There is no $old_volume volume, so there is nothing to copy."
  exit 0
fi

# Two servers must never use the same data folder at once
if [ -n "$(docker ps -q --filter "volume=$old_volume")" ]; then
  echo "A container is still using the $old_volume volume. Stop it first, e.g. with: docker compose down"
  exit 1
fi

echo "Starting the Postgres 18 server..."
docker compose up -d --wait --quiet-pull postgres

existing=$(docker compose exec -T postgres psql -U postgres -Atc \
  "SELECT count(*) FROM pg_database WHERE datname NOT IN ('postgres', 'template0', 'template1')")
if [ "$existing" != "0" ]; then
  echo "The Postgres 18 server already has databases, so nothing was copied. To replace them with the old data, run:"
  echo "  docker compose down && docker volume rm ${project}_postgres_data"
  echo "and then run this script again."
  exit 1
fi

echo "Starting a Postgres 17 server on the $old_volume volume..."
docker run -d --rm --name "$old_container" -v "$old_volume:/var/lib/postgresql/data" postgres:17 > /dev/null
trap 'docker stop "$old_container" > /dev/null' EXIT
for _ in $(seq 60); do
  docker exec "$old_container" pg_isready -U postgres -q && break
  sleep 1
done

echo "Copying the databases..."
# The postgres role already exists in the new server, so its CREATE ROLE statement is left out
docker exec "$old_container" pg_dumpall -U postgres \
  | sed '/^CREATE ROLE postgres;$/d' \
  | docker compose exec -T postgres psql -U postgres -q -v ON_ERROR_STOP=1 > /dev/null

echo "Done. Once everything works, remove the old volume with: docker volume rm $old_volume"
