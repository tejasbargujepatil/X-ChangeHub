#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 077
mkdir -p runtime
for name in scrape grafana; do
 test -s runtime/$name || openssl rand -hex 32 >runtime/$name
done
test -f runtime/targets.json || echo '[]' >runtime/targets.json
