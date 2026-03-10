this worked to backup the pg database:

```bash
docker compose -p coremfg2 -f docker-compose.yml exec -T db \
  pg_dump -U openproject -d openproject -x -O > /tmp/openproject-16.dump
```