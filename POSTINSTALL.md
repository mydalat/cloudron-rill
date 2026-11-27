Rill has no accounts of its own: everyone who can open this app can also edit the project and read all data.
Restrict access to the right users or groups in the app's Access settings.

* The project lives in `/app/data/project`. Settings are in `/app/data/env.sh` (restart the app after editing).
* Set `RILL_PREVIEW=true` for a dashboard-only view without the code editor.
* Rill's MCP endpoint is `/mcp`. Clients authenticate with HTTP Basic using a Cloudron account (this bypasses 2FA: use a dedicated account).
