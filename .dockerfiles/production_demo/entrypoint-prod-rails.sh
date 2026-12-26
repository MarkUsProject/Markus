#!/usr/bin/env bash

bundle exec rails db:prepare

rm -f ./tmp/pids/server.pid

# Then exec the container's main process (what's set as CMD in the Dockerfile or compose.yaml).
exec "$@"
