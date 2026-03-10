#!/bin/bash
# File: /opt/coremfg/internal/openproject/backup_simple.sh

BACKUP_DIR="/opt/coremfg/internal/openproject/_backups"
DAILY_DIR="${BACKUP_DIR}/daily"
DB_CONTAINER="coremfg-project-openproject-db"
DB_USER="openproject"
DB_NAME="openproject"
OPDATA_DIR="/opt/coremfg/internal/openproject/opdata"

mkdir -p "$BACKUP_DIR" "$DAILY_DIR"

NOW_TS=$(date +"%Y-%m-%d-%H%M")
BACKUP_FILE="${BACKUP_DIR}/${NOW_TS}-openproject-dump.sql"
ASSETS_FILE="${BACKUP_DIR}/${NOW_TS}-openproject-assets.tar"

# === Step 1: 8-hour backup ===
echo "Creating 8-hour backup: $BACKUP_FILE"
docker exec -i $DB_CONTAINER pg_dump -U $DB_USER -d $DB_NAME -x -O > "$BACKUP_FILE"

echo "Creating assets archive from $OPDATA_DIR: $ASSETS_FILE"
tar -cf "$ASSETS_FILE" -C "$OPDATA_DIR" .

# === Step 2: Keep last 3 8-hour backups ===
echo "Rotating 8-hour backups..."
ls -1t $BACKUP_DIR/*-openproject-dump.sql 2>/dev/null | tail -n +4 | xargs -r rm -f

# === Step 3: Promote daily backup at midnight ===
HOUR=$(date +%H)
if [[ "$HOUR" == "00" ]]; then
    DAILY_FILE="${DAILY_DIR}/${NOW_TS}-openproject-dump.sql"
    echo "Promoting backup to daily archive: $DAILY_FILE"
    cp "$BACKUP_FILE" "$DAILY_FILE"

    # Keep last 5 daily backups
    echo "Rotating daily backups..."
    ls -1t $DAILY_DIR/*.sql 2>/dev/null | tail -n +6 | xargs -r rm -f
fi

echo "Backup complete at $(date)"