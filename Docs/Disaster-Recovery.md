# Backup, encryption and disaster recovery

## 1. Choose your recovery path

The updater creates a plaintext backup before changing code. There is no standalone backup-only command. Use a separately managed backup process for routine backups. The encryption tools are standalone; update.sh does not automatically encrypt and restore.sh accepts a directory, not an encrypted file.

Always use protected encrypted storage outside the application and public web roots. Stop all database and document writers for a consistent backup. Never use real client data for an unapproved recovery drill.

## 2. Locate and verify a backup

From the reviewed application checkout, set BACKUP to the exact absolute directory printed by update.sh (replace the example):

```bash
export BACKUP="$HOME/legal-desk-backups/REPLACE_WITH_BACKUP_DIRECTORY"
bash installer/verify-backup.sh "$BACKUP"
```

Expect all five payload checksums to report OK and backup verification to pass. COMPLETE is not proof of a successful database restore or authenticity. Older unmarked backups require manual review.

## 3. Encrypt a verified backup

Install age on the backup and recovery hosts, and Python 3 on the recovery host. Generate the recovery key on a separate trusted recovery machine, not the production server:

```bash
umask 077
mkdir -p "$HOME/legal-desk-keys"
age-keygen -o "$HOME/legal-desk-keys/recovery.key"
age-keygen -y "$HOME/legal-desk-keys/recovery.key"
```

Save the private key securely offline with a protected secondary copy. Losing it may make recovery impossible. Transfer only the public recipient (age1...) to the backup host. Never share the private key or commit it to Git.

On the backup host, from the reviewed application checkout:

```bash
read -rp 'Public age recipient: ' AGE_RECIPIENT
umask 077
mkdir -p "$HOME/legal-desk-encrypted"
export ENCRYPTED="$HOME/legal-desk-encrypted/$(basename "$BACKUP").tar.age"
bash installer/encrypt-backup.sh "$BACKUP" "$AGE_RECIPIENT" "$ENCRYPTED"
stat -c '%a %n' "$ENCRYPTED"
sha256sum "$ENCRYPTED"
```

Expect mode 600. Record the checksum securely and transfer the encrypted file off-host. The original plaintext backup remains; the utility never deletes it. Verify actual decryption and restoration before approving plaintext retention or disposal. Encryption protects confidentiality and detects payload corruption, but does not establish sender identity. Use trusted backup provenance.

## 4. Decrypt on an isolated recovery host

Transfer the encrypted archive securely and obtain the private key through the approved recovery process. From a reviewed checkout, adjust the example encrypted filename to the actual transferred file:

```bash
umask 077
mkdir -p "$HOME/legal-desk-recovery"
export ENCRYPTED="$HOME/legal-desk-encrypted/REPLACE_WITH_ARCHIVE.tar.age"
export BACKUP="$HOME/legal-desk-recovery/decrypted-backup"
bash installer/decrypt-backup.sh "$ENCRYPTED" \
    "$HOME/legal-desk-keys/recovery.key" "$BACKUP"
bash installer/verify-backup.sh "$BACKUP"
```

The destination must not exist. Expect a verified directory with mode 700 and files mode 600. Wrong keys, corrupt ciphertext and unsafe archive members are rejected. Decryption creates temporary plaintext; use protected storage and inspect for leftovers after an abrupt interruption. Do not assume deletion securely erases SSD or snapshot data.

## 5. Restore and validate

Use the automated isolated recovery procedure below with BACKUP pointing to the verified plaintext directory (original or decrypted). Never import an updater dump into production during a drill: it contains database-selection and potentially destructive statements.

## Prerequisites

Use a disposable Linux VM with its own MySQL instance, no production database access, no public web access, and PHP/Composer/Node prerequisites. Transfer the selected backup securely; restrict permissions to the recovery operator. Treat the backup as sensitive, trusted input. Disable outbound network access for the restored application (allow dependency downloads separately before starting it). Do not run queue workers or the scheduler. Do not reuse live administrator or application database passwords.

## Verify

From a reviewed feature/guided-installer checkout run:

```bash
bash installer/verify-backup.sh "$BACKUP"
```

Older backups without STATUS and SHA256SUMS are not accepted by this verifier. Create a new backup with the enhanced updater first. A checksum is not a signature or proof of restore success.

## Manual recovery (advanced alternative)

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

Keep backups encrypted at rest and off-host. Use the standalone encryption procedure above; the updater does not encrypt automatically. Quiesce writers, workers and scheduled jobs before backup to minimise inconsistencies between SQL and files. Checksums do not authenticate a backup.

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

Reported successful: WSL installation, updater backup, manual and automated isolated recovery, recovery of three fictional PDFs, encryption/decryption byte-for-byte comparison, restrictive permissions, wrong-key/corruption rejection, destination protection and cleanup. All three local regression suites passed. Full restoration from the decrypted archive, post-restore comparisons and authorization checks, latest CI and production acceptance remain unconfirmed.
