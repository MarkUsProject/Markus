#!/usr/bin/env bash

# The prepare service sets up the database before this runs: see prepare-prod.sh

rm -f ./tmp/pids/server.pid

# Then exec the container's main process (what's set as CMD in the Dockerfile or compose.yaml).
exec "$@"
