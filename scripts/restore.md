# OpenProject Postgres Docker Compose Restore Procedure

This document describes the sequence to restore an OpenProject database from a backup using Docker Compose in a multi-container setup.

> **Prerequisite:** The backup SQL file exists in `/opt/coremfg/internal/openproject/_backups/`.

---

## 1. Stop application containers

```bash
docker compose -p coremfg-project stop web worker
```

**Purpose:**
Stops the web and worker containers to avoid open connections to the database during the restore. Dropping a live database would fail if connected.

---

## 2. Drop the existing database

```bash
docker exec -i coremfg-project-openproject-db \
  psql -U openproject -d postgres -c "DROP DATABASE IF EXISTS openproject;"
```

**Purpose:**
Removes the old `openproject` database to ensure a clean restore.

> Connects to the `postgres` system database to avoid the “cannot drop currently open database” error.

---

## 3. Recreate the database

```bash
docker exec -i coremfg-project-openproject-db \
  psql -U openproject -d postgres -c "CREATE DATABASE openproject OWNER openproject;"
```

**Purpose:**
Creates a new, empty `openproject` database with the correct owner. This ensures proper permissions for OpenProject.

---

## 4. Copy the backup file into the database container

```bash
docker cp /opt/coremfg/internal/openproject/_backups/2026-03-10-1526-openproject-dump.sql \
  coremfg-project-openproject-db:/tmp/openproject.sql
```

**Purpose:**
Transfers the SQL backup file into the container so `psql` can restore it.

---

## 5. Restore the backup into the new database

```bash
docker exec -i coremfg-project-openproject-db \
  psql -U openproject -d openproject -f /tmp/openproject.sql
```

**Purpose:**
Executes the SQL file to populate the newly created database with all tables, data, and schema from the backup.

---

## 6. Clean up the backup file inside the container

```bash
docker exec -i coremfg-project-openproject-db rm /tmp/openproject.sql
```

**Purpose:**
Removes the temporary SQL file from the container to free disk space and avoid clutter.

---

## 7. Start the application containers and follow logs

```bash
docker compose -p coremfg-project up web worker
```

**Purpose:**
Restarts the web and worker containers. Using `up` (instead of `start`) attaches the logs, so you can monitor migrations, seeds, and connections in real-time.

---

### ✅ Notes / Best Practices

* Always stop `web` and `worker` before dropping the database.
* Ensure the backup file path is correct and accessible.
* After restore, verify logs for any migration errors or warnings.
* For `.pgdump` custom backups, use `pg_restore` instead of `psql -f`.