#!/bin/bash

set -eo pipefail
trap 'echo "Install FAILED at line $LINENO: $BASH_COMMAND" >&2' ERR

echo "Starting Recogito Studio Install"

# Use the operator's untracked config.local.json when present, otherwise the default config.json
CONFIG_FILE=./docker/config/config.json
if [ -f ./docker/config/config.local.json ]; then
    CONFIG_FILE=./docker/config/config.local.json
fi
echo "Using config file $CONFIG_FILE"

# Clone the client

echo "Cloning recogito-client"

rm -rf ./recogito-client
git clone --single-branch --branch main --depth 1 https://github.com/recogito/recogito-client.git

# Remove the default client config
rm -f ./recogito-client/src/config.json

# Copy the custom config
cp "$CONFIG_FILE" ./recogito-client/src/config.json

# Build the client
cd ./recogito-client

echo "Building Client docker container"

rm -f .env
# Filter out any values not read by the client.
# Keep TRIGGER_*: the NER plugin reads TRIGGER_NER_SECRET_KEY and
# TRIGGER_SERVER_URL from this build-time .env.
grep -E '^[[:space:]]*(export[[:space:]]+)?(PUBLIC_[A-Z0-9_]*|SUPABASE_SERVERCLIENT_URL|SUPABASE_SERVICE_KEY|SITE_URL|ROOM_SECRET|IIIF_[A-Z0-9_]*|MAIL_[A-Z0-9_]*|INVITE_CRYPTO_KEY|TRIGGER_[A-Z0-9_]*|MULTI_TENANT|INSTALLED_PLUGINS)=' ../docker/.env > .env

# Load the full env into the shell
set -a && source ../docker/.env && set +a

# Build 
docker build --pull --no-cache -t recogito-studio-client:latest .

# Start docker

echo "Starting Postgres and waiting for it to be healthy"
cd ../docker

docker network inspect recogito >/dev/null 2>&1 || docker network create recogito

# --wait fails the install if a container doesn't become running/healthy within the timeout
docker compose -f ./docker-compose.postgres.yml up -d --wait --wait-timeout 300

echo "Starting Supabase"
docker compose -f ./docker-compose.yml -f ./docker-compose.client.yml up -d --wait --wait-timeout 300

# Start Portainer
echo "Starting Portainer"
docker compose -f ./docker-compose.portainer.yml up -d --wait --wait-timeout 300

cd ..

# Clone the server src

echo "Cloning recogito-server"

rm -rf ./recogito-server
git clone --single-branch --branch main --depth 1 https://github.com/recogito/recogito-server.git

# Remove the default server config
rm -f ./recogito-server/config.json

# Copy the custom config
cp "$CONFIG_FILE" ./recogito-server/config.json

cd ./recogito-server


npm install

PGSSLMODE=disable npx supabase db push --yes --db-url postgresql://postgres:$POSTGRES_PASSWORD@localhost:$POSTGRES_PORT/postgres --include-all

# Deploy the job worker Edge Function (project import/export)
echo "Deploying project import/export function"
rm -rf ../docker/volumes/functions/process-job
cp -R ./supabase/functions/process-job ../docker/volumes/functions/process-job
(cd ../docker && docker compose -f ./docker-compose.yml -f ./docker-compose.client.yml restart functions)

sleep 5

# Postgres calls the job worker at this URL; default to the internal gateway
export JOB_WORKER_URL="${JOB_WORKER_URL:-http://api-gw:8000/functions/v1/process-job}"

node ./create-default-groups.js -f ./config.json

# Remove the client and server repos

echo "Removing repositories"

cd ..

rm -rf ./recogito-client/
rm -rf ./recogito-server/

echo "Recogito Studio Installed!"