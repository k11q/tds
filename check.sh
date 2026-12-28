#!/bin/sh
# Everything that must pass before a commit. The server tests need Docker, and are skipped without it.
# They also use `TDS_TEST_URL` if it is set, and then start no server.
set -eu
cd "$(dirname "$0")"

if [ -n "${TDS_TEST_URL:-}" ]; then :
elif docker info >/dev/null 2>&1; then
    # This accepts Microsoft's licence for the free edition that is for development and tests.
    id=$(docker create --platform linux/amd64 -e ACCEPT_EULA=Y -e MSSQL_PID=Developer -e MSSQL_SA_PASSWORD=Test-1234 \
        -p 127.0.0.1::1433 mcr.microsoft.com/mssql/server:2025-latest)
    trap 'docker rm -f "$id" >/dev/null' EXIT
    docker cp -q testdata "$id:/var/opt/mssql/testdata"
    docker cp -q testdata/mssql.conf "$id:/var/opt/mssql/mssql.conf"
    docker start "$id" >/dev/null
    until docker logs "$id" 2>&1 | grep -q 'Recovery is complete'; do
        [ "$(docker inspect -f '{{.State.Running}}' "$id")" = true ] || { docker logs "$id" 2>&1 | tail -5; exit 1; }
        sleep 1
    done
    export TDS_TEST_URL="sqlserver://sa:Test-1234@$(docker port "$id" 1433/tcp)/master?sslmode=disable"
else
    echo "Docker is not running, so the server tests are skipped."
fi
blood check
blood lint
blood test "$@"
