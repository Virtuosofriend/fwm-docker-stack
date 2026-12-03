-- Login and database for Umami in fwm-postgres. Run once, before starting Umami:
--   docker exec -i fwm-postgres psql -U weather -d weather -v pw="<UMAMI_DB_PASSWORD>" < umami/create-db.sql
-- Use a hex password (openssl rand -hex 24): it goes into a connection URL unescaped.

CREATE ROLE umami LOGIN PASSWORD :'pw' CONNECTION LIMIT 15;
CREATE DATABASE umami OWNER umami;
REVOKE ALL ON DATABASE umami FROM PUBLIC;
