#!/usr/bin/env bash
# Prepares the app once, before the services that run it start. Run by the prepare service in compose.yaml.
set -e

cp .dockerfiles/database.yml.postgresql config/database.yml

# Creates and seeds the database if it does not exist, then runs any pending migrations
bundle exec rails db:prepare

# strip newlines from end of structure.sql (revert when/if https://github.com/rails/rails/pull/46454 is implemented)
sed -i -e :a -e '/^\n*$/{$d;N;};/\n$/ba' /app/db/structure.sql
