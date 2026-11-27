Rill has no accounts of its own: everyone who can open this app can also edit the project and read all data.
Restrict access to the right users or groups in the app's Access settings.

* Settings are in `/app/data/env.sh` (restart the app after editing). Set `RILL_PREVIEW=true` for a dashboard-only view.
* Without git, the project lives in `/app/data/project`.
* Project from git: set `RILL_GIT_URL` (SSH URL), `RILL_GIT_BRANCH` and `RILL_GIT_SUBDIR` in `env.sh` and restart. The app prints its
  deploy key in the log (also in `/app/data/.ssh/deploy_key.pub`): add it to the repository as a read-only deploy key and restart again.
  The repository is pulled every 5 minutes and Rill reloads changed files.
* Connector credentials go in `/app/data/rill.env` (copied to the project's `.env`), never in git.
* Rill's MCP endpoint is `/mcp`. Clients authenticate with HTTP Basic using a Cloudron account (this bypasses 2FA: use a dedicated account).
