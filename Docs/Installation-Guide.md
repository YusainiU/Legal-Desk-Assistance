# Installation and maintenance guide

Start here if you are installing Legal Desk Assistance for the first time. The guided tools are experimental: local installation and backup/recovery have been tested, but production acceptance is outstanding. Use fictional data in staging first.

## 1. Choose your task

| Task | Tool |
| --- | --- |
| New installation | install.sh |
| Existing installation update and pre-update backup | update.sh |
| Verify a backup | installer/verify-backup.sh |
| Encrypt or decrypt a backup | installer/encrypt-backup.sh / installer/decrypt-backup.sh |
| Isolated recovery | restore.sh |

See [Backup, encryption and recovery](Disaster-Recovery.md), [FAQ](Installer-FAQ.md) and [security audit status](Installer-Security-Audit.md).

## 2. Prepare your computer

Use Ubuntu Linux or WSL Ubuntu, as a normal deployment user, not root. Install Git, Bash, PHP 8.4.1 or newer, Composer 2, Node.js 22.12 or newer, npm, MySQL client and a reachable MySQL server. PHP extensions checked include pdo_mysql, mbstring, dom, curl, openssl, fileinfo, tokenizer and zip. Composer checks additional package requirements. For backups install mysqldump, tar, flock, realpath and sha256sum; for encryption install age and Python 3. On Ubuntu:

```bash
sudo apt update
sudo apt install age python3 acl shellcheck
```

Install missing PHP/Node versions from trusted supported sources; do not bypass platform requirements. Production also needs Apache, PHP-FPM, TLS, ClamAV and a scheduler.

## 3. Obtain the installer

Download install.sh from a reviewed GitHub revision, inspect it before execution and keep it outside the new application directory. For current branch testing:

```bash
mkdir -p "$HOME/legal-desk-setup"
cd "$HOME/legal-desk-setup"
curl -fL https://raw.githubusercontent.com/YusainiU/Legal-Desk-Assistance/feature/guided-installer/install.sh -o install.sh
less install.sh
bash install.sh --check-only
```

After merge, use a reviewed main revision or release tag instead of the feature branch in both the download URL and --ref. The installer defaults to main; pin a reviewed commit for reproducible installation. A successful prerequisite check is not a production security check.

## 4. Install locally (recommended first)

```bash
bash install.sh --ref feature/guided-installer --mode local
```

Respond to the prompts:

| Prompt | Example / action |
| --- | --- |
| Installation directory | legal-desk-assistance (must not exist) |
| Application URL | http://localhost:8000 |
| Database option | 1 existing empty database; 2 create new local database; 3 cancel |
| Database name | legal_desk_assistance |
| Database user | legal_desk_user |
| Database host | 127.0.0.1 |
| Database port | 3306 |

Option 1: ask your database administrator to create an empty database and a dedicated user with privileges scoped to that database. Enter its password at the hidden prompt. Retry incorrect credentials when offered. Use explicit TCP (127.0.0.1), not localhost, to remain compatible with the updater.

Option 2: choose sudo socket authentication, root password or a custom local MySQL administrator. The administrator must have schema/user creation and grant privileges and access to mysql.user. Password authentication may prompt more than once. The installer generates the application password and saves it in the restricted .env. If names already exist, choose different names or cancel; existing objects are not overwritten. Standalone provisioning is also available via bash installer/database.sh from a reviewed checkout; it displays the generated password, so protect terminal output.

The installer clones the revision, configures .env, installs dependencies, builds assets, migrates the empty database and prompts for Super Admin initialization. Follow the account prompts and retain credentials securely.

## 5. Open and test the application

```bash
cd "$HOME/legal-desk-setup/legal-desk-assistance"
php artisan serve --host=127.0.0.1 --port=8000
```

Open http://localhost:8000. Sign in with the initialized Super Admin account. Configure Firm Settings, create a test contact and case, upload a fictional document and verify download. Stop the server with Ctrl+C. See [User Tutorial](User-Tutorial.md).

## 6. Production installation (administrator only)

Use a reviewed revision, --mode production and an HTTPS URL. Choose a new directory under /var/www writable by the deployment account. Confirm migrations only for the dedicated empty database. The interactive installer offers optional SMTP/AI configuration and a deployment wizard; these can also be run later from the application root:

```bash
bash installer/services.sh
bash installer/deployment.sh
```

The services helper requires ACL tools for safe configuration replacement. Keep AI disabled unless approved. The deployment wizard requires an existing dedicated PHP-FPM pool/service identity, Apache and TLS certificates; it offers ACL changes, ClamAV and scheduler setup and generates an Apache candidate. It does not activate Apache configuration or obtain certificates. Review the candidate, verify the pool/socket and public-only document root, run apache2ctl configtest and reload manually. Follow the [README production checklist](../README.md#production-deployment-ubuntu--apache--mysql). Verify HTTPS, login, private document authorization, scanner signatures, mail, scheduler, permissions and backups before opening access. Do not use artisan serve in production.

## 7. Non-interactive installation (advanced)

Use --non-interactive with INSTALL_DIR, APP_URL, DB_DATABASE, DB_USERNAME, DB_PASSWORD and optional DB_HOST/DB_PORT supplied securely in the environment. Production requires CONFIRM_MIGRATE=yes. Initialize Super Admin afterward using php artisan legal-desk:setup-super-admin. Avoid secrets in shell history; clear exported inputs afterward. The environment writer rejects quotes, dollar signs, backslashes and control characters in passwords; use a strong compatible generated secret or manual configuration. Use a clean shell without conflicting inherited application settings.

## 8. Update an existing installation

Do not run install.sh again. From the existing clean Git application root, review the target revision and test it in staging. The updater must already be present at a reviewed revision. It requires a forward target, installed Composer dependencies, simple MySQL TCP configuration matching .env and standard local storage roots. It rejects localhost, DB_URL, sockets, read/write splitting and symlinked storage. Custom/external storage requires separate arrangements.

Before proceeding: test recovery, stop ALL database and document writers on every host (web traffic, active requests, workers, scheduler, integrations), check disk space and use a protected encrypted filesystem outside the application and web roots. Disk checks are estimates, not a guarantee. Do not use root.

```bash
git status
git rev-parse HEAD
umask 077
mkdir -p "$HOME/legal-desk-backups"
bash update.sh REVIEWED_REF "$HOME/legal-desk-backups"
```

Replace REVIEWED_REF with the reviewed commit/tag/branch. Confirm the displayed revisions and writer suspension only if true. The updater creates and verifies a plaintext backup before checkout, installs locked dependencies, builds assets, migrates, caches configuration and views, requests queue restart and exits maintenance mode. It does not regenerate APP_KEY or seed data. Verify web-service ACLs, HTTPS, authentication, documents, migrations and email before reopening traffic and restarting stopped workers/scheduler.

Record the exact backup path printed by the updater. Follow [Backup, encryption and recovery](Disaster-Recovery.md) to verify and encrypt it. Encryption is a separate command, not an updater flag. There is no dedicated backup-only script; a same-revision update still runs deployment operations and is not a harmless backup-only command.

### Check an Auditor proposal without deploying

In an isolated clean installation, use the exact [Auditor verifier at 0fcdb22](https://github.com/YusainiU/Laravel-Security-Auditor/blob/0fcdb2226c3e306fad28556945f15400b3cae90b/bin/proposal-ci) from a trusted checkout outside the application. This version is pinned by SHA-256 in the updater. The installed rc.5 package lacks the helper. Leave vendor files untouched.

Use full base and candidate commit IDs from the administrator's review for this installation. Supply the short branch name of an already fetched origin branch and the absolute verifier path. The branch must be available locally in a full Git clone.

```bash
bash update.sh --verify-proposal "$BASE_SHA" "$APPROVED_SHA" "$REVIEW_BRANCH" "$VERIFIER"
```

The check takes the updater lock, rejects a dirty tree or file maintenance marker, and compares the installed HEAD and resolved branch with the supplied pair. The candidate must be a direct child containing only regular lockfile modifications. Success prints the verified commit and exits before backup, checkout, dependency installation or migration. No application services are called.

This is a Git check only. It cannot authenticate approval, verify active recovery holds or authorize deployment. It releases the lock on exit. The ordinary two-argument updater remains a separate interactive operation. Never chain the two commands or automate the confirmation prompt. Automated promotion requires independent admission checks and revalidation under the deployment lock.

### Record a signed administrator decision

For an isolated acceptance installation, use the [approval-aware Auditor helper and policy](https://github.com/YusainiU/Laravel-Security-Auditor/blob/0ee1896c233b2c6b031e1adc9266e94ccfa50350/docs/update-proposals.md#signed-administrator-review-on-an-existing-server). The updater pins this helper by digest. The earlier helper remains valid only for the Git check. Signed review requires an installed Auditor supporting `security:deployment-lock --check-admission`. The current rc.5 installation lacks that command option. Do not edit vendor files to enable it.

Use the protected deployment account, a unique installation identifier and an independently verified administrator key. Store the request privately outside the application. From a clean checkout, supply the deployed base, proposed full commit ID, already fetched origin branch and absolute path to the pinned helper.

```bash
umask 077
bash update.sh --approval-request "$BASE_SHA" "$CANDIDATE_SHA" "$REVIEW_BRANCH" "$VERIFIER" > "$REQUEST"
```

On the administrator workstation, review the target, time, full revision pair and diff. Sign the exact request with the separate administrator key as documented in the linked policy. Return the original request and adjacent `.sig` file. Within 15 minutes of issuance, use the absolute path of the original request.

```bash
bash update.sh --accept-proposal "$BASE_SHA" "$CANDIDATE_SHA" "$REVIEW_BRANCH" "$VERIFIER" "$REQUEST"
```

Both modes check the Git target and application preflight under the updater lock. A hold, maintenance marker, unavailable preflight or incompatible helper blocks processing. Acceptance records the signed decision once in the private Git policy directory and exits. Preserve the receipt even after failure. These modes never start the deployment path, authorize a migration or clear recovery evidence. Keep production remediation disabled.

### Rehearse a signed deployment in isolation

This development path is restricted to a newly provisioned disposable testing application on loopback. Never repurpose a live installation or change its environment. Use the [execution helper at ae4cb0c](https://github.com/YusainiU/Laravel-Security-Auditor/blob/ae4cb0cd4b568b5655341785e97a60714194e73a/bin/proposal-ci) outside the checkout and install the matching Auditor through the fixture lockfile. Use a clean deployment account, trusted PATH, PHP cURL and DOM, file maintenance, uncached testing configuration and a dedicated HTTP listener at the configured loopback URL with an explicit port. Use disposable storage, cache and database services. Use a private parent directory owned by the deployment user (0700) on the same filesystem as vendor, bootstrap/cache and public/build. The updater creates a private sibling directory there. Keep Git metadata private.

Test the same routing shape as the intended server on a private listener. The guard accepts only HTTP or HTTPS on `127.0.0.1` with an explicit port and an optional path of letters, digits, underscores and hyphens, for example `https://127.0.0.1:8443/legal-desk-assistance`. For TLS, the fixture PHP client must trust the certificate chain and the certificate must cover the loopback IP. Use an isolated trust store for disposable tests. Keep certificate and host verification enabled. Redirects are rejected. The welcome page must link the actual Vite stylesheet at the configured origin and path. Run `python3 tests/installer/health.py` with OpenSSL and PHP CLI to exercise those checks. The standalone test creates a temporary certificate and does not change system trust.

Use a dedicated PHP built-in server for this disposable check with `php -d opcache.enable=0 -S 127.0.0.1:PORT -t public` from the fixture root. Replace PORT with the designated port. The built-in server can retain old classes even when `opcache.enable_cli` is off. Disable OPcache for this listener process only. Keep the listener isolated. Forward the `X-Deployment-Challenge` request header and `X-Deployment-Runtime` response header on `/up` without caching. Each probe requires a new response bound to the absolute installation path, both lockfile hashes, the loaded Laravel version and Composer runtime package versions and references. The updater compares those inputs with the locks checked against Git during promotion and recovery. Use a runtime-only Composer install without development packages. A missing or stale response blocks health verification.

This check covers a fresh request on the testing listener. It cannot verify every PHP-FPM worker, preloaded class or background process. The host owner must demonstrate a runtime refresh and writer shutdown on the intended topology before production acceptance.

A loopback rehearsal cannot establish production routing or trust. Production remains blocked pending independent validation of the actual HTTPS origin, certificate, web identity, writer shutdown and recovery.

The signed deployment build needs a Linux host with unprivileged user namespaces, a trusted Node installation, npm with a `bin/npm-cli.js` entry point and `/usr/bin/bwrap` (tested with Bubblewrap 0.9.0). Run `bash tests/installer/build-isolation.sh` as the deployment account in the disposable environment first. If that check fails, stop and review the host. Do not weaken host policy or run as root. The ordinary installer and manual updater are unchanged.

Complete the isolated build and application tests first. In the clean CI checkout of the exact candidate, generate a complete asset record outside the tree. Use an absolute output filename.

```bash
set -euo pipefail
export LC_ALL=C
test "$(git rev-parse HEAD)" = "$CANDIDATE_SHA"
php installer/verify-assets.php --deployment
sha256sum public/build/manifest.json public/build/assets/* > "$CI_RECORD"
```

The deployment account must verify the artifact origin and candidate against the protected CI run. Copy that record as a new regular file at `.git/security-auditor/assets-$CANDIDATE_SHA.sha256` with mode 0600 before requesting a deployment signature. Protect it with the signer policy. The signature binds the Git revisions. The separate CI record relies on trusted transfer and storage. The updater compares all validated paths and bytes before consuming approval and again after promotion. Missing or different output blocks success.

Stop ordinary traffic, workers, scheduled tasks and all other writers. Leave only the dedicated health listener. In the clean fixture with the policy above, prepare a separate execution request.

```bash
umask 077
bash update.sh --deployment-request "$BASE_SHA" "$CANDIDATE_SHA" "$REVIEW_BRANCH" "$HELPER" > "$REQUEST"
```

The signer must verify the target, revisions, complete diff, test results, paused writers and recovery plan. Sign the exact request on the independent administrator workstation with the same OpenSSH command as above. The execution purpose includes the paused writer attestation. Keep writers paused until the result has been checked. The protected job receiving the signed pair runs the following once.

```bash
bash update.sh --deploy-proposal "$BASE_SHA" "$CANDIDATE_SHA" "$REVIEW_BRANCH" "$HELPER" "$REQUEST"
```

The job stages Composer and npm installs and a Vite build in a private directory, rechecks approval and admission, then replaces the locked dependencies and built assets under maintenance. It runs no migrations. It checks both fresh audits, health, the welcome page and served asset bytes. The previous vendor, build and bootstrap cache directories remain under the printed private operation directory. Keep that directory, approvals and receipts confidential. Before resuming writers, compare both complete Vite trees with `bash tests/installer/compare-build.sh "$CI_ROOT" "$DEPLOYED_ROOT"` using the exact reviewed revision in both checkouts. Investigate any difference.

If a move or post-promotion check fails, the updater attempts recovery only with a working guard, matching ownership, clear admission and the expected candidate revision. It checks each directory against the device and inode pairs in `trees` before moving anything back. A restored deployment still returns failure. The identities establish directory continuity only. Check the restored content against the protected baseline before resuming writers.

A hard stop cannot run the exit handler. Missing `vendor` or `bootstrap/cache` can prevent the guard from booting. Both gaps left maintenance in place in a disposable Laravel 13.47.0 rehearsal. Keep the host isolated. Under exclusive coordination, reconcile the receipt, revisions, maintenance identity, status and all three tree pairs with the private operation directory. For each pair, locate the original in place or under `previous` and the replacement under `stage`, in place or under `failed`. If either identity is missing, duplicated or unexpected, stop. Retain the failed state and use an independently verified backup in a separate disposable restore. Require operator review of the original revision, checksums, holds, maintenance ownership, application and asset health before any return to service. Preserve all evidence and keep ordinary traffic and workers stopped. Never remove a lock, maintenance file or approval receipt to retry. Production execution remains unsupported.

Composer and npm still download packages as the fixture account with plugins and install scripts disabled. The updater runs the Vite build offline inside Bubblewrap with read-only project files and private temporary storage. Only `public/build` persists. The signed path accepts the manifest and listed CSS, JavaScript and WOFF2 assets only. Missing isolation or unexpected files stop preparation before the approval claim. Review the dependency changes and compare the build with CI. This isolation does not authenticate asset content or constrain PHP code after promotion.

### Confirm a dependency deployment from your terminal

On an approved disposable installation, a solo operator can use their authenticated deployment account and confirm the update once in its terminal. Use a deployment account whose terminal access is restricted to the operator. Keep the web identity and unattended build jobs out of that account and its protected installation policy. The terminal carries the account's authority.

Use the same disposable prerequisites, protected helper, isolated build, reviewed lock diff and protected CI asset record described above. The deployment account must own `.git/security-auditor` with mode 0700 and its `target` file with mode 0600. The target file identifies the exact installation in the prompt. Run this from the approved fixture with the full base and candidate commits and an already fetched review branch:

```bash
bash update.sh --deploy-confirmed-proposal "$BASE_SHA" "$CANDIDATE_SHA" "$REVIEW_BRANCH" "$HELPER"
```

The updater stages and checks the candidate, then shows the installation and both commits. Type `yes` only after reviewing the exact update, testing the recovery plan and pausing all writers. The updater waits up to five minutes. It verifies the Git target, CI asset record and admission again, records the confirmation in the private operation directory, and proceeds through the same health checks and recovery path. Each run needs its own confirmation. Keep the confirmation and operation evidence private.

This mode is restricted to the disposable testing environment and its loopback health route. Production remains audit-only.

For the disposable PHP-FPM variant, use a dedicated pool with OPcache disabled and a private HTTPS listener on `127.0.0.1`. Set the FastCGI server parameter `LEGAL_DESK_DISPOSABLE_PROBE` to `1` for the health route on that listener. Pass the actual TLS state and peer address to PHP using `HTTPS=on` and `REMOTE_ADDR`. Keep the parameter out of shared routes and derive it from server configuration. The deployment and web accounts need read access to the published lockfiles. Keep deployment policy and backup paths private.

### Verify frontend assets

Installation, update and recovery check the Vite manifest and its referenced files after building. To repeat the check from the application root, run `php installer/verify-assets.php`. It must find the stylesheet and case summary entry points, every referenced chunk and nonempty readable assets within the build directory. Installation and update stop before migrations if this fails.

Before reopening traffic, verify the welcome page and the referenced CSS and JavaScript over HTTP. A healthy `/up` response can coexist with missing assets. A failed check after checkout requires the recovery procedure below.

## 9. If something fails

The installer retains partial files and database objects. Do not rerun against a partially migrated database or delete existing data. The updater attempts to restore access on early backup failure; after checkout begins it leaves maintenance mode where possible. Keep writers stopped, inspect the reported phase and backup, and consult the recovery guide. Never blindly rerun, regenerate APP_KEY, run migrate:fresh or roll back code after database changes. See [FAQ](Installer-FAQ.md).
