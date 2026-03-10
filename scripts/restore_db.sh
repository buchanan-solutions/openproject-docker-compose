#!/usr/bin/env bash
set -euo pipefail

# -------------------------
# OpenProject Restore Script
# -------------------------
# Auto-restores the latest backup from _backups into Docker Compose setup.
# Stops services, drops/recreates DB, restores backup, cleans up, restarts services.
# -------------------------

# CONFIG
COMPOSE_PROJECT="coremfg-project"
BACKUP_DIR="/opt/coremfg/internal/openproject/_backups"
OPDATA_DIR="/opt/coremfg/internal/openproject/opdata"
DB_CONTAINER_NAME=$(docker ps --format '{{.Names}}' | grep "${COMPOSE_PROJECT}-openproject-db")
DB_NAME="openproject"
DB_USER="openproject"
TMP_BACKUP="/tmp/openproject.restore"

# -------------------------
# Step 0: Let user choose backup
# -------------------------
echo "🔍 Searching for available backups in $BACKUP_DIR ..."

# Collect both top-level and daily backups, most recent first, limit to 8 newest
mapfile -t BACKUPS < <(ls -1t \
  "$BACKUP_DIR"/*-openproject-dump.sql \
  "$BACKUP_DIR"/daily/*-openproject-dump.sql 2>/dev/null | head -n 8)

if [[ ${#BACKUPS[@]} -eq 0 ]]; then
  echo "❌ No backup files found in $BACKUP_DIR or its daily subdirectory."
  exit 1
fi

echo "Available backups (most recent first):"
for i in "${!BACKUPS[@]}"; do
  idx=$((i + 1))
  echo "  [$idx] ${BACKUPS[$i]}"
done

CHOICE=""
while :; do
  read -rp "Enter the number (1-${#BACKUPS[@]}) of the backup to restore: " CHOICE
  # Ensure CHOICE is an integer in range
  if [[ "$CHOICE" =~ ^[0-9]+$ ]] && (( CHOICE >= 1 && CHOICE <= ${#BACKUPS[@]} )); then
    break
  fi
  echo "⚠️  Invalid selection. Please enter an integer between 1 and ${#BACKUPS[@]}."
done

SELECTED_BACKUP=${BACKUPS[$((CHOICE - 1))]}
echo "🔹 Selected backup: $SELECTED_BACKUP"

# -------------------------
# Step 1: Stop application containers
# -------------------------
echo "⏹ Stopping web and worker containers..."
docker compose -p "$COMPOSE_PROJECT" stop web worker

# -------------------------
# Step 2: Drop existing DB
# -------------------------
echo "💥 Dropping existing database if it exists..."
docker exec -i "$DB_CONTAINER_NAME" \
  psql -U "$DB_USER" -d postgres -c "DROP DATABASE IF EXISTS $DB_NAME;"

# -------------------------
# Step 3: Recreate DB
# -------------------------
echo "✨ Creating new database..."
docker exec -i "$DB_CONTAINER_NAME" \
  psql -U "$DB_USER" -d postgres -c "CREATE DATABASE $DB_NAME OWNER $DB_USER;"

# -------------------------
# Step 4: Copy backup into container
# -------------------------
echo "📦 Copying backup into DB container..."
docker cp "$SELECTED_BACKUP" "$DB_CONTAINER_NAME":"$TMP_BACKUP"

# -------------------------
# Step 5: Restore backup
# -------------------------
echo "🛠 Restoring database..."

# Determine file type
EXT="${SELECTED_BACKUP##*.}"
if [[ "$EXT" == "sql" ]]; then
    docker exec -i "$DB_CONTAINER_NAME" \
      psql -U "$DB_USER" -d "$DB_NAME" -f "$TMP_BACKUP"
elif [[ "$EXT" == "pgdump" ]]; then
    docker exec -i "$DB_CONTAINER_NAME" \
      pg_restore -U "$DB_USER" -d "$DB_NAME" "$TMP_BACKUP"
else
    echo "❌ Unsupported backup type: $EXT"
    exit 1
fi

# -------------------------
# Step 5b: Restore assets (if available)
# -------------------------
ASSETS_BACKUP="${SELECTED_BACKUP/-openproject-dump.sql/-openproject-assets.tar}"
if [[ -f "$ASSETS_BACKUP" ]]; then
  echo "📁 Restoring assets from $ASSETS_BACKUP into $OPDATA_DIR ..."
  mkdir -p "$OPDATA_DIR"
  echo "This step may require sudo to adjust file permissions/ownership."
  sudo tar -xpf "$ASSETS_BACKUP" -C "$OPDATA_DIR"
else
  echo "ℹ️ No matching assets archive found (expected $ASSETS_BACKUP). Skipping assets restore."
fi

# -------------------------
# Step 6: Cleanup
# -------------------------
echo "🧹 Removing temporary backup file..."
docker exec -i "$DB_CONTAINER_NAME" rm "$TMP_BACKUP"

# -------------------------
# Step 7: Restart services and stream logs
# -------------------------
echo "🚀 Starting web and worker containers..."
docker compose -p "$COMPOSE_PROJECT" up web worker

echo "✅ Restore complete. Follow logs above for verification."