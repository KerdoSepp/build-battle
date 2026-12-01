#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo 'Build Battle: localhost:34876 | Press Ctrl+C to stop Rojo.'
exec rojo serve default.project.json --color never
