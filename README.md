# postgres_fdw Example: `subscription_db` ↔ `webapi_db`

This repository contains a self-contained example demonstrating how to connect two PostgreSQL databases with `postgres_fdw` so that a local `webapi_db` can query live subscription data in a remote `subscription_db` without copying records.

## Repository Layout

```
├── Guide.md                # Detailed end-to-end setup guide
├── README.md               # (This file) quick start instructions
├── scripts/
│   └── setup_example.sh    # Bash automation for provisioning DBs + FDW
└── sql/
    ├── subscription_schema.sql  # Remote schema + sample data
    ├── webapi_schema.sql        # Local schema + sample data
    └── fdw_setup.sql            # postgres_fdw configuration script
```

## Prerequisites

- PostgreSQL 13+ with `postgres_fdw` extension installed
- Local superuser (defaults to `postgres`) able to create databases/roles
- `psql` available in PATH
- Unix shell (tested on bash)

## Quick Start

1. **Clone / download** this repo and ensure the scripts are executable:
   ```bash
   chmod +x scripts/setup_example.sh
   ```

2. **(Optional) Override defaults** by exporting environment variables before running the script:
   ```bash
   export WEBAPI_DB=webapi_db
   export SUBSCRIPTION_DB=subscription_db
   export WEBAPI_ADMIN=webapi_admin
   export SUBSCRIPTION_READONLY=subscription_readonly
   export DB_SUPERUSER=postgres
   export DB_HOST=localhost
   export DB_PORT=5432
   ```

3. **Provision databases, roles, schemas, and FDW objects**:
   ```bash
   ./scripts/setup_example.sh
   ```
   The script will:
   - Create the `webapi_db` and `subscription_db` databases if missing
   - Create the `webapi_admin` (local) and `subscription_readonly` (remote) roles with demo passwords
   - Apply `sql/subscription_schema.sql` to seed remote tables (`plans`, `subscriptions`, `payment_methods`, `invoices`)
   - Apply `sql/webapi_schema.sql` to seed local tables (`users`, `api_keys`, `sessions`)
   - Apply `sql/fdw_setup.sql` to install `postgres_fdw`, define the foreign server/user mapping, and import the subscription tables into the local `sub_data` schema

4. **Verify access** by connecting to `webapi_db` and running sample queries (see `Guide.md` Step 4 & 5):
   ```sql
   \c webapi_db
   SELECT COUNT(*) FROM sub_data.subscriptions;
   SELECT u.email, s.status
   FROM users u
   LEFT JOIN sub_data.subscriptions s ON u.user_id = s.user_id;
   ```

## Customization

- Edit `sql/fdw_setup.sql` to point to a real remote host, SSL options, or a different list of tables to import.
- Adjust passwords/roles to align with your security practices. Store credentials in `.pgpass` for production use.
- Extend the schemas or materialized views as described in `Guide.md` for analytics and monitoring scenarios.

## Learn More

`Guide.md` provides:
1. Architecture diagrams and configuration file templates
2. Remote role preparation steps
3. Verification queries, performance tuning tips, and monitoring scripts
4. Security and deployment checklists

Use the README for a quick bootstrap and the guide for deeper operational details.

## FastAPI Demo API

1. Install dependencies (preferably in a virtualenv):
   ```bash
   pip install -r requirements.txt
   ```
2. Copy `.env.example` to `.env` and ensure `DATABASE_URL` points at the `webapi_db` created by `scripts/setup_example.sh`.
3. Start the server:
   ```bash
   uvicorn app.main:app --reload
   ```
4. Try endpoints:
   - `GET /health` – confirms DB connectivity.
   - `GET /users/{user_id}/subscription` – joins local users with remote subscription data.
   - `GET /subscriptions/summary` – reads from the materialized view created during setup.
   - `GET /monitoring/foreign-tables` – lists FDW table metadata.
