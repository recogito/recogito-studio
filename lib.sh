#!/bin/bash

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CLIENT_REPO_URL=https://github.com/recogito/recogito-client.git

CLIENT_VERSION_FILE="$LIB_DIR/.client-version"

# Writes the values the client reads from the env file $1 to $2, for the client image build.
# This is an allowlist so that secrets the client doesn't read, such as TRIGGER_ACCESS_TOKEN,
# stay out of the image. A new variable the client or a plugin reads has to be added here.
write_client_env() {
    grep -E '^[[:space:]]*(export[[:space:]]+)?(PUBLIC_[A-Z0-9_]*|SUPABASE_SERVERCLIENT_URL|SUPABASE_SERVICE_KEY|SITE_URL|ROOM_SECRET|IIIF_[A-Z0-9_]*|MAIL_[A-Z0-9_]*|INVITE_CRYPTO_KEY|TRIGGER_PROJECT_ID|TRIGGER_SECRET_KEY|TRIGGER_SERVER_URL|TRIGGER_NER_SECRET_KEY|MULTI_TENANT|INSTALLED_PLUGINS)=' "$1" > "$2"
}

# Records the commit of the client checkout at $1 as the running client version.
record_client_version() {
    git -C "$1" rev-parse HEAD > "$CLIENT_VERSION_FILE"
}
