#!/bin/bash
# Simulate 1 week of 8-hour backups in seconds

BACKUP_DIR="/opt/coremfg/internal/openproject/_backups_test"
DAILY_DIR="${BACKUP_DIR}/daily"
DB_CONTAINER="coremfg-project-openproject-db"  # won't actually call docker
mkdir -p "$BACKUP_DIR" "$DAILY_DIR"

# Simulate 7 days * 3 backups per day = 21 backups
START_TS=$(date -d "2026-03-03 00:00" +%s)
SECONDS_PER_BACKUP=$((8*3600))  # 8 hours
SIM_SPEED=2000  # 8hr = 2 seconds (approx)

for i in {0..20}; do
    # Simulated timestamp
    SIM_TS=$((START_TS + i * SECONDS_PER_BACKUP))
    TS_STR=$(date -d "@$SIM_TS" +"%Y-%m-%d-%H%M")
    BACKUP_FILE="${BACKUP_DIR}/${TS_STR}-openproject.dump"

    # Fake backup file
    echo "Backup $i simulated at $TS_STR" > "$BACKUP_FILE"

    # === Rotate 8-hour backups: keep last 3 ===
    ls -1t $BACKUP_DIR/*-openproject.dump 2>/dev/null | tail -n +4 | xargs -r rm -f

    # === Promote daily backups at simulated midnight ===
    HOUR=$(date -d "@$SIM_TS" +%H)
    if [[ "$HOUR" == "00" ]]; then
        DAILY_FILE="${DAILY_DIR}/${TS_STR}-openproject.dump"
        cp "$BACKUP_FILE" "$DAILY_FILE"
        # Keep last 5 daily backups
        ls -1t $DAILY_DIR/*.dump 2>/dev/null | tail -n +6 | xargs -r rm -f
    fi

    # Fast-forward: sleep a tiny bit to simulate 8 hours
    sleep 0.1
done

echo "Simulation complete."