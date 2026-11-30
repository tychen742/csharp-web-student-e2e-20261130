# Requirements

Students can run and change an inventory CRUD app locally, then push to main to build, test, and deploy to their own dedicated Ubuntu 24.04 x64 VPS. A one-core, roughly 1 GB VPS is a classroom pilot target; resource requirements must be measured for each expanded application. Builds run on GitHub, not on the VPS. No editor server or database daemon is required.

SQLite records and data-protection keys persist across deployments and reboot. Apache and the app start automatically. Deployments use a dedicated restricted credential, pinned host key, validation of archives, one database backup, one rollback release, and post-deployment health checks. Deployment remains disabled until each student configures their own server, repository variables, and secrets.

Authentication, authorization, HTTPS/domain provisioning, automated database schema migrations, multiple apps on one VPS, and zero-downtime deployment are outside the initial starter. Use only synthetic data until these features are added as appropriate.
