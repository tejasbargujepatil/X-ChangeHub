#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
id=$(docker run -d --rm --network none --cpus 2 --memory 768m --tmpfs /var/lib/postgresql/data:size=300m -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine -c max_connections=130)
trap 'docker stop -t 2 "$id" >/dev/null' EXIT
for i in {1..30}; do if docker exec "$id" pg_isready -U postgres >/dev/null; then break; fi; sleep 1; done
bash tools/staging/gen.sh | docker exec -i "$id" psql -q -v ON_ERROR_STOP=1 -U postgres
docker exec -i "$id" sh -c 'cat >/tmp/mix.sql' <<'SQL'
\set member random(1,10000)
\set choice random(1,10)
\if :choice <= 5
select member_inbox(md5(:member::text)::uuid,'{"action":"network","topic":"Careers"}');
\elif :choice <= 8
select member_inbox(md5(:member::text)::uuid,'{"action":"mySupport"}');
\else
select session_catalog(md5(:member::text)::uuid);
\endif
SQL
for c in 1 10 25 50 100; do
echo "Concurrent clients $c"
docker exec "$id" pgbench -U postgres -n -f /tmp/mix.sql -T 10 -c "$c" -j 2 -M prepared -l --log-prefix=/tmp/run postgres
docker exec "$id" sh -c 'awk "{print \$3}" /tmp/run.* |sort -n |awk "{a[NR]=\$1} END{print \"p95 ms\",a[int(NR*.95+1)]/1000,\"p99 ms\",a[int(NR*.99+1)]/1000}"; for f in /tmp/run.*;do unlink "$f";done'
done
