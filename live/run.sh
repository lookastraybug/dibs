#!/bin/sh
cd "$(dirname "$0")/.." || exit 1
exec bench/.venv/bin/python -W ignore live/live.py "$@"
