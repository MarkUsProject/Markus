#!/usr/bin/env bash
# Updates all MarkUs non-system dependencies, then runs the provided command (if any)

scripts/deps-updater.sh

# Execute the provided command
exec "$@"
