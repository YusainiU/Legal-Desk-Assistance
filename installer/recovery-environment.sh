#!/usr/bin/env bash
# Generate a minimal isolated recovery environment in the current directory.
set -Eeuo pipefail
umask 077
[[ $# == 3 && -n ${RECOVERY_PASSWORD:-} ]] || { echo "Recovery environment arguments missing" >&2; exit 1; }
python3 - "$1" "$2" "$3" <<'PY'
import os,re,sys
from pathlib import Path
source=Path(sys.argv[1]).read_text()
keys=re.findall(r'^APP_KEY=(base64:[A-Za-z0-9+/=]+)\s*$',source,re.M)
if len(keys)!=1:
    sys.exit('Expected one standard Laravel APP_KEY; manual recovery required')
settings={
'APP_NAME':'"Legal Desk Recovery"', 'APP_KEY':keys[0], 'APP_ENV':'local',
'APP_DEBUG':'false','APP_URL':'http://127.0.0.1:8003','DB_CONNECTION':'mysql',
'DB_HOST':'127.0.0.1','DB_PORT':sys.argv[3],'DB_DATABASE':sys.argv[2],
'DB_USERNAME':'legal_desk_recovery','DB_PASSWORD':os.environ['RECOVERY_PASSWORD'],
'SESSION_DRIVER':'file','CACHE_STORE':'file','QUEUE_CONNECTION':'sync',
'MAIL_MAILER':'log','AI_CASE_ASSISTANT_ENABLED':'false','DOCUMENT_SCAN_ENABLED':'false',
'FILESYSTEM_DISK':'local'}
try:
    with open('.env','x') as f:
        f.write(''.join(f'{k}={v}\n' for k,v in settings.items()))
except FileExistsError:
    sys.exit('Recovery environment already exists; refusing to overwrite .env')
except OSError as exc:
    sys.exit(f'Unable to write recovery environment: {exc}')
PY
