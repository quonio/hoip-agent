#!/bin/bash
# What is on the Hoip panel: `shelf.sh list [--json]`, `shelf.sh latest [--image]`.
# Reads Hoip's shelf.json only (see bin/hoip-agent).
exec "$(cd "$(dirname "$0")/../.." && pwd)/bin/hoip-agent" shelf "$@"
