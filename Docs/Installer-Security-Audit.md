# Installer security audit and release record

## Release scope

Initial experimental guided installer, updater, backup verification, isolated recovery and standalone age encryption/decryption. Not approved for unattended production upgrades or certified for confidential client data. See [installation](Installation-Guide.md), [recovery](Disaster-Recovery.md) and [FAQ](Installer-FAQ.md).

## Audit status

| ID | Priority | Finding | Status / remaining work |
| --- | --- | --- | --- |
| AUD-01 | High | Inherited environment overrides | Guards added; broader integration verification pending |
| AUD-02 | High | Deployment permissions | Partial; validate new files, sensitive caches and PHP-FPM ACLs |
| AUD-03 | High | Effective DB configuration | Comparison added; integration verification pending |
| AUD-04 | High | SQL/storage consistency | Writer suspension required; no atomic snapshot or enforced quiescence |
| AUD-05 | High | Backup encryption | Standalone tools tested; updater integration, encrypted restore drill and policy pending |
| AUD-06 | Medium | MySQL defaults | Dedicated defaults file and explicit TCP; login-path caveat remains |
| AUD-07 | Medium | DB naming | Validation added; installer/updater localhost inconsistency remains |
| AUD-08 | Medium | Configuration writes | Atomic replacement and ACL preservation added; concurrency and failure cleanup review pending |
| AUD-09 | Medium | Credential cleanup | Partial; abrupt termination and Docker credential exposure remain |
| AUD-10 | Medium | Disk space | Basic estimates; database size and combined filesystem demand not fully accounted for |
| AUD-11 | Medium | Storage configuration | Standard local roots and symlink checks; custom disks and special files require further review |
| AUD-12 | Medium | Migration verification | Pending |
| AUD-13 | Medium | Health checks | Pending |
| AUD-14 | Medium | Interrupted recovery | Pending |
| AUD-15 | Medium | PHP-FPM/CLI compatibility | Pending |
| AUD-16 | Low | Error codes | Pending |
| AUD-17 | Low | Duration reporting | Pending |
| AUD-18 | Low | Structured reports | Pending |

## Validation record

Operator reported successful WSL installation, updater backup, isolated manual and automated restoration, fictional PDF recovery, encryption/decryption equality and restrictive permissions, wrong-key/corruption rejection, destination protection and temporary cleanup. Local smoke, recovery and encryption regression suites passed. The operator subsequently reported successful Bash syntax checks, ShellCheck at warning severity and git diff --check, plus Gitleaks scanning 286 commits across local refs with no leaks found (exit 0). Exact local/remote revision equality has not been confirmed. CI execution, full restore from decrypted archive, migration-changing update, production ACL and deployment acceptance remain unconfirmed.

## Release gates

Before merge, review branch differences, scan for secrets, verify CI and document accepted limitations. Before production use, test a representative staging deployment and full recovery, including file checksums, record contents, authorization and service permissions. Establish encrypted storage, off-host copies, key custody and retention policy. Keep all writers stopped during backup; no automatic rollback or backup-only script is provided. Never interpret checksum success as proof of restorability.

## Release notes

Added guided interactive/non-interactive installation, local MySQL provisioning, optional production helpers, forward-only updater with pre-update backup, checksum verification, isolated Docker-based recovery, standalone age encryption/decryption and installer regression CI. No automatic encryption or direct ciphertext restore is provided in this release.
