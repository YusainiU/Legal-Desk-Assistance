# Installer FAQ and release validation

## Why does the installer stop on an existing directory or database?

It is for fresh installations only. Use a new empty database and destination. Do not delete an existing installation to satisfy the installer.

## Why is the Apache configuration not activated automatically?

Existing sites, aliases, TLS certificates and PHP-FPM pools may conflict. Review the generated candidate, verify the pool user and socket, run apache2ctl configtest and reload only after approval.

## Why does a password fail environment validation?

The current writer rejects quotes, dollar signs, backslashes and control characters. Configure those values manually using valid Laravel dotenv syntax; never weaken a password to satisfy the installer.

## Why is the application still offline after an upgrade?

A failed update deliberately retains maintenance mode. Consult Installation-Guide.md, validate backups and investigate migrations before restoring service. Never run migrate:fresh on client data.

## Why are my new files not writable after an update?

Review deployment and PHP-FPM ownership and ACLs, including new files and directories. Never use chmod 777. Confirm the service account can read configuration and write only required runtime directories.

## Release checklist (not yet verified)

- [ ] GitHub Actions syntax, ShellCheck and smoke tests pass.
- [ ] Fresh Ubuntu 24.04 and 26.04 installations with supported PHP and Node.
- [ ] WSL local installation and login.
- [ ] Production dedicated hostname and existing HTTPS Alias deployments.
- [ ] Existing directory/database rejection and invalid credentials.
- [ ] SMTP, AI opt-in, ClamAV signatures and private document access.
- [ ] Scheduler and demo expiry with dedicated service identity.
- [ ] Forward upgrade with fictional case records and documents; compare APP_KEY and data.
- [ ] Failed backup, dependency build and migration scenarios; verify maintenance mode.
- [ ] Restore SQL, documents and environment into isolated environment; verify old release.
- [ ] Verify new files' ACLs, web access restrictions and application health.
- [ ] Review release checklist and obtain approval before merging.

Run local non-destructive checks with bash tests/installer/smoke.sh. These do not exercise real MySQL, Apache, privileged changes or Laravel migrations. Use disposable environments and fictional data for integration tests.

### Phase 4.1: database setup

Interactive install.sh now clones the selected release before presenting the database menu. Choose an existing empty database or provision a new local database. For provisioning choose sudo socket authentication, root password, or a custom local administrator with access to mysql.user and schema creation/grant privileges. The MySQL client prompts for the administrator password twice (validation and creation); it is not stored by the installer. The application password is generated automatically and stored in the restricted .env on successful configuration. Standalone bash installer/database.sh remains available and displays the generated application password. Existing database credentials can be retried; empty passwords are rejected. Non-interactive mode requires an existing database. Provisioning failures may leave partial objects and failed installations retain the cloned directory; inspect both before retrying, never delete existing data blindly. Automatic provisioning is local only. Test all authentication paths on disposable MySQL before release.

Database provisioning reports existing database names and usernames separately. Choose to retry with alternative names without cloning again, or cancel. No existing objects are deleted or overwritten. Password-based administrators may be prompted again for each conflict check.

### Updater backup integrity and recovery (Phase 5.1)

Fresh installations create local storage directories. If storage/app is absent during an update, investigate the configured document storage and confirm it is genuinely empty before authorizing directory creation. The updater checks source readability and backup destination writability before maintenance mode. Backups contain STATUS (INCOMPLETE or COMPLETE) and SHA256SUMS; verify with (cd "$BACKUP" && sha256sum -c SHA256SUMS). COMPLETE means backup operations and checksum verification succeeded, not that a restore was tested. Do not restore an incomplete backup as a full set. On pre-checkout backup failure the updater attempts to exit maintenance mode; verify access before resuming workers. Once checkout begins, failures leave the application offline where possible: inspect the reported phase and backup, and follow the reviewed restore plan. No automatic rollback is performed. Keep backups private and off-host according to policy. Existing backups created by older scripts do not contain these markers. The updater must itself be upgraded or obtained from a reviewed revision before these safeguards apply.

## Why does restore.sh report Docker permission denied or an occupied port?

Run `groups`, `getent group docker` and `docker ps`. If authorised by the host administrator, add your account to the Docker group and start a fresh login session (or use `newgrp docker`). Docker group access is effectively root-level access. Never run restore.sh with sudo or make the Docker socket world-writable. If the daemon is unavailable, check its service and local Docker context.

The recovery utility checks connectivity and loopback port availability before cloning. If 3308 is occupied, it suggests another locally bindable port and permits retrying your selection. Check `docker ps --format 'table {{.Names}}\t{{.Ports}}'` and `ss -ltn` if needed. Port availability can change after preflight. If container creation fails, inspect the named container and partial directory; remove only confirmed disposable failed resources or use a new destination. Existing successful recoveries are not automatically deleted.
