# Installer FAQ and release validation

## Why does the installer stop on an existing directory or database?

It is for fresh installations only. Use a new empty database and destination. Do not delete an existing installation to satisfy the installer.

## Why is the Apache configuration not activated automatically?

Existing sites, aliases, TLS certificates and PHP-FPM pools may conflict. Review the generated candidate, verify the pool user and socket, run apache2ctl configtest and reload only after approval.

## Why does a password fail environment validation?

The current writer rejects quotes, dollar signs, backslashes and control characters. Configure those values manually using valid Laravel dotenv syntax; never weaken a password to satisfy the installer.

## Why is the application still offline after an upgrade?

After checkout begins, a failed update deliberately retains maintenance mode where possible; earlier backup failures attempt to restore service. Consult Installation-Guide.md, validate backups and investigate migrations before restoring service. Never run migrate:fresh on client data.

## Why are my new files not writable after an update?

Review deployment and PHP-FPM ownership and ACLs, including new files and directories. Never use chmod 777. Confirm the service account can read configuration and write only required runtime directories.

## Release checklist (partially verified)

- [ ] GitHub Actions syntax, ShellCheck and smoke tests pass.
- [ ] Fresh Ubuntu 24.04 and 26.04 installations with supported PHP and Node.
- [x] WSL local installation and login (reported development test).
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

## Why does recovery reject my backup or destination?

Use a trusted backup with COMPLETE status and a matching SHA256SUMS manifest. The verifier rejects older unmarked, incomplete or corrupted backups. Do not edit the manifest to hide corruption. Use a new destination; the recovery utility does not overwrite an existing application or automatically delete partial resources. See [Disaster Recovery](Disaster-Recovery.md).

## Why does the recovered application use a different database password and URL?

Recovery generates new credentials for an isolated MySQL container and preserves the original APP_KEY. It intentionally omits live service credentials and disables AI and scanning for the drill. Review stored settings and block outbound application traffic before launch. Do not generate a new APP_KEY, run migrations, or start the scheduler during initial verification. Set APP_URL to an available local browser port.

## How do I validate changes before release?

```bash
for script in install.sh update.sh restore.sh installer/*.sh tests/installer/*.sh; do
    bash -n "$script" || exit 1
done
shellcheck -S warning -s bash -x install.sh update.sh restore.sh installer/*.sh tests/installer/*.sh
bash tests/installer/smoke.sh
bash tests/installer/recovery.sh
bash tests/installer/encryption.sh
```

Check the Installer validation workflow in GitHub Actions for the exact revision. Mocked tests are not live database or production tests. The workflow does not itself configure required merge checks.

### Development acceptance record

Reported successful: WSL fresh installation with root-password database provisioning, forward update without migration changes, backup verification and corruption rejection, manual and automated isolated restoration, and restoration of three fictional PDFs. Earlier Docker permission and occupied-port failures motivated preflight hardening. Keep the release checklist open until latest CI, real preflight retest, post-restore record/file comparisons and download authorisation, migration-changing upgrade and production deployment tests are confirmed. Do not interpret these development results as production certification.

## Why does the updater reject inherited settings or localhost?

Use a clean deployment shell and explicit TCP database host (127.0.0.1 for local MySQL). MySQL localhost can select a Unix socket rather than TCP; review and test the connection before changing configuration. The updater compares effective database settings with .env and uses a dedicated defaults file for mysqldump. MySQL login-path files can still be read by some client versions; use a dedicated deployment account without conflicting login paths. Service configuration edits require acl tools and preserve the existing environment group, mode and access ACL before replacement. Do not edit configuration concurrently with deployment or service setup.

## How do I encrypt or restore an encrypted backup?

Follow [Backup, encryption and disaster recovery](Disaster-Recovery.md). Install age, generate a private recovery key on a trusted separate host, and supply only its public recipient to encrypt-backup.sh. The original plaintext remains. Decrypt on protected storage into a new directory, verify it and pass that directory to restore.sh. There are no encryption flags on update.sh or restore.sh.

## Why does age reject my key or archive?

A wrong private key or corrupted payload is rejected. Check the recipient and securely recorded archive checksum; do not edit the archive or bypass verification. Existing output paths are intentionally rejected. Use a new destination. Temporary files are cleaned on ordinary failure, but abrupt termination can leave confidential plaintext.

## Can I run a backup without upgrading?

There is no dedicated backup-only script yet. A same-revision update still installs dependencies, rebuilds assets and runs migrations. Use a separately managed consistent backup process for routine backups.

## Why does Git fetch stall over SSH?

Retry separately; for this public repository HTTPS is an alternative. Check git remote -v and use git fetch origin && git checkout --detach origin/feature/guided-installer only in a clean test checkout. If changing the fetch URL, retain a separate SSH push URL if needed.

## Latest validation status

Local encryption, smoke and recovery regression suites passed. Manual encryption/decryption, byte-for-byte comparison, wrong-key rejection, corrupted ciphertext rejection, destination protection and cleanup passed. Latest GitHub Actions execution and full restore from decrypted backup remain unconfirmed. See [security audit status](Installer-Security-Audit.md).
