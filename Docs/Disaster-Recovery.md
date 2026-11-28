# Phase 6 — Isolated disaster recovery drill

Never import an updater dump into a production MySQL server during a drill. The dump uses --databases and can contain CREATE DATABASE, USE and DROP TABLE statements. Selecting a different database on the mysql command line does not redirect those statements.

## Prerequisites

Use a disposable Linux VM with its own MySQL instance, no production database access, no public web access, and PHP/Composer/Node prerequisites. Transfer the selected backup securely; restrict permissions to the recovery operator. Treat the backup as sensitive, trusted input. Disable outbound network access for the restored application (allow dependency downloads separately before starting it). Do not run queue workers or the scheduler. Do not reuse live administrator or application database passwords.

## Verify

From a reviewed feature/guided-installer checkout run:

```bash
bash installer/verify-backup.sh "$BACKUP"
```

Older backups without STATUS and SHA256SUMS are not accepted by this verifier. Create a new backup with the enhanced updater first. A checksum is not a signature or proof of restore success.

## Restore

On the isolated VM only, clone the repository into a new directory, checkout the commit in previous-commit, and confirm the working tree is clean. Review the dump's database name and SQL before import. Confirm the MySQL server is the disposable instance and the database does not already exist. Import with a local administrator:

```bash
mysql -u root -p < "$BACKUP/database.sql"
```

Create a new local application database user with a fresh random password and grant privileges only on the restored database. Do not use the root account in the application.

Copy environment to .env (mode 600). Preserve APP_KEY exactly; change DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME and DB_PASSWORD to the isolated instance and new user. Set APP_URL to the local test URL, APP_ENV=local, APP_DEBUG=false, MAIL_MAILER=log, QUEUE_CONNECTION=sync, AI_CASE_ASSISTANT_ENABLED=false, and remove external service credentials. Check effective settings before running Artisan; do not expose the environment file in logs. Keep network isolation even after changing settings.

Inspect the archive before extracting: reject absolute paths, traversal, links and special files; only ordinary files and directories under storage/app are expected. Extract only trusted archives into the fresh checkout, as an unprivileged user, not root. Do not overwrite an existing application.

```bash
mkdir -p storage/app/private storage/app/public storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
tar -tzf "$BACKUP/storage.tar.gz"
# After inspection:
tar --no-same-owner --no-same-permissions -xzf "$BACKUP/storage.tar.gz"
composer install --prefer-dist --no-interaction
composer check-platform-reqs
npm ci
npm run build
php artisan config:clear
php artisan migrate:status
php artisan schedule:list
php artisan serve --host=127.0.0.1 --port=8003
```

Do not run key:generate or migrate during the initial restoration verification. Check login, record counts, sample case data, document downloads, settings and encrypted data. Compare original and restored file checksums. Record recovery time and discrepancies. A production recovery requires a separately reviewed cutover and restore plan; this drill does not implement automatic rollback.

## Acceptance

Record the backup revision, verification output, isolated database import result, restored record counts, file checksum comparisons, login and document checks, elapsed time and any failures. Destroy the disposable VM and securely handle its backup copies after approval.

## Automated isolated recovery

From a reviewed installer branch checkout, run as a non-root user:

```bash
bash restore.sh "$BACKUP" "$HOME/legal-desk-recovery/new-app"
```

The destination must not exist. The script verifies the backup and archive, checks Docker daemon access and requires a local Unix-socket Docker endpoint. It suggests the first locally bindable loopback port in 3308–3399, allows invalid or occupied selections to be retried, and checks again before cloning. A port check is not a reservation; another process or Docker allocation may still cause container creation to fail. Inspect the reported container and directory before retrying; nothing is automatically deleted.

Use only trusted disposable data on an isolated host. Review effective application settings and network isolation before launching. Compare record counts, APP_KEY (without printing it), permanent document checksums and download authorisation. Run `bash tests/installer/recovery.sh` for mocked preflight regression tests; these do not replace a real recovery drill.

## Backup contents and recovery acceptance procedure

| File | Purpose |
| --- | --- |
| STATUS | COMPLETE only after backup and checksum operations succeed |
| SHA256SUMS | Integrity manifest for the five payload files |
| database.sql | MySQL single-database dump including database selection |
| environment | Original environment, including sensitive APP_KEY and credentials |
| storage.tar.gz | Local storage/app files, including private case documents |
| previous-commit | Revision to restore |
| target-commit | Intended update revision, not the recovery revision |

Keep the backup encrypted at rest and off-host using a separately managed backup process; the updater does not encrypt it. Quiesce writers, workers and scheduled jobs before backup to minimise inconsistencies between SQL and files. Checksums do not authenticate a backup.

Before a planned drill, record source counts and permanent document checksums while writes are stopped:

```bash
umask 077
mkdir -p "$HOME/recovery-evidence"
find storage/app/private/case-documents -type f -print0 | sort -z | xargs -0 -r sha256sum > "$HOME/recovery-evidence/documents.sha256"
php artisan tinker --execute='foreach (["matters", "case_documents", "contacts", "users"] as $table) { echo $table . ": " . DB::table($table)->count() . PHP_EOL; }' > "$HOME/recovery-evidence/records.txt"
```

For automated recovery, verify the local Docker context and daemon first. Docker group membership is root-equivalent. Use a dedicated disposable host, not a production Docker daemon. Clear inherited application/database environment overrides before running recovery. The script accepts a standard unquoted Laravel base64 APP_KEY and the updater single-database dump format; other formats require manual review. It generates a minimal recovery environment with new database credentials, mail logging, AI and scanning disabled for the drill. It does not enforce network isolation; the operator must do so.

After recovery, from the new application directory, check the effective database connection against the reported loopback port and recovery username before querying records. Verify:

```bash
git rev-parse HEAD
cat "$BACKUP/previous-commit"
cmp -s <(grep '^APP_KEY=' "$BACKUP/environment") <(grep '^APP_KEY=' .env) && echo 'APP_KEY matches'
php artisan migrate:status
sha256sum -c "$HOME/recovery-evidence/documents.sha256"
find storage/app/private/case-documents -type f -print0 | sort -z | xargs -0 -r sha256sum > "$HOME/recovery-evidence/restored-documents.sha256"
diff -u "$HOME/recovery-evidence/documents.sha256" "$HOME/recovery-evidence/restored-documents.sha256"
php artisan tinker --execute='foreach (["matters", "case_documents", "contacts", "users"] as $table) { echo $table . ": " . DB::table($table)->count() . PHP_EOL; }' > "$HOME/recovery-evidence/restored-records.txt"
diff -u "$HOME/recovery-evidence/records.txt" "$HOME/recovery-evidence/restored-records.txt"
```

Use securely transferred baseline evidence when the drill is on a separate host. An empty document manifest is not evidence of document recovery. Check migration status for unexpected pending migrations; do not apply them to make a drill pass. Set APP_URL to an unused local browser port and clear configuration after review. Test login, case details, document downloads and guest/denied-page access using fictional data. Compare downloaded files to the originals. Record elapsed time, discrepancies and exact revisions. Do not start scheduled tasks or queue workers. Do not treat case ownership as a per-case access boundary.

If recovery fails, inspect the reported phase, directory and container. Retain evidence securely; retry using a new destination and available port. Remove only explicitly identified disposable resources after approval, including their associated test volumes if no longer needed. Never prune unrelated Docker resources. A production incident requires a separately approved restore and cutover plan.

## Development drill results

The operator reported successful manual and automated recovery on WSL with isolated MySQL containers, and successful restoration of three fictional PDF documents. Backup and archived-document checksums passed. Separate confirmation of post-restore checksum comparisons and download authorisation, the latest preflight regression suite and CI run, and production recovery acceptance is still outstanding.
