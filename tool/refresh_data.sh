#!/usr/bin/env bash
# Fills a folder with the data files that are published beside the app.
#
# Usage: tool/refresh_data.sh LIVE FOLDER [all]
#
# It starts from the files that are live now, at the address LIVE, so a source
# that is down keeps its last good file. The backup of the app's sources is
# refreshed every time, and the other files when they are due:
# - NOAA's data, when it is six hours old
# - the record of calm days, when the newest day is missing
# - the wind model, when a new week's one can be fitted
# GitHub starts scheduled runs late and skips some, so no file waits for one run.
# With "all", NOAA's data and the calm days are refreshed even if they are not due.
set -euo pipefail

live=$1
folder=$2
when=--if-due
if [[ "${3:-}" == all ]]; then when=; fi
mkdir -p "$folder"

for name in climate wind_model calm_days; do
  curl --fail --silent --location --retry 3 --output "$folder/$name.json" "$live/$name.json" ||
    rm -f "$folder/$name.json"
done

# The workflow compiles the tool, because it runs every hour.
${BACKUP_TOOL:-dart run tool/build_backup.dart} "$folder" "$live/"

# The Monday that the newest week in a model starts on.
newest_week() {
  python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["models"][-1]["from"])' "$1" 2>/dev/null
}

# On a tie, this commit's model wins, because its settings may have changed.
model=$folder/wind_model.json
if [[ ! "$(newest_week "$model")" > "$(newest_week assets/wind_model.json)" ]]; then
  cp assets/wind_model.json "$model"
fi

python3 tool/build_climate.py "$folder/climate.json" $when ||
  echo "::warning::NOAA's data could not be refreshed."

python3 tool/build_calm_days.py "$folder/calm_days.json" $when ||
  echo "::warning::The record of calm days could not be refreshed."

# A week's model needs all of the Friday before it, which is in by 03:00 on the
# Saturday. That is 45 hours before the week starts.
due=$(python3 -c 'from datetime import *
day = (datetime.now(timezone.utc) + timedelta(hours=45)).date()
print(day - timedelta(day.weekday()))')
if [[ "$(newest_week "$model")" < "$due" ]]; then
  if python3 research/wind_forecast.py; then
    cp assets/wind_model.json "$model"
  else
    echo "::warning::The wind model could not be fitted again."
  fi
fi
