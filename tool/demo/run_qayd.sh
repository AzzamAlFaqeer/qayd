#!/usr/bin/env bash
# Qayd has no input files: seeded synthetic demo data, no PIN by default.
set -uo pipefail
bash tool/demo/record_and_drive.sh build/app/outputs/flutter-apk/app-debug.apk dev.azzam.qayd tool/demo/steps_qayd.json demo-out
