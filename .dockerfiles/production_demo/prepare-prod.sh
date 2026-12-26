#!/usr/bin/env bash
# Prepares the app once, before the services that run it start. Run by the prepare service in compose-prod.yaml.
set -e

# Creates the database if it does not exist, then runs any pending migrations
bundle exec rails db:prepare
