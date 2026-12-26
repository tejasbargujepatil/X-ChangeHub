#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 077
mkdir -p runtime
for name in scrape grafana; do
 test -s runtime/$name || openssl rand -hex 32 >runtime/$name
done
test -f runtime/targets.json || echo '[]' >runtime/targets.json

# Install only the signed browser-side JSON connector. Keep it separate from
# Grafana's persistent data, which may contain older auto-installed plugins.
python3 - <<'PY'
import hashlib, pathlib, tempfile, zipfile, subprocess
name = "marcusolsson-json-datasource"
root = pathlib.Path("runtime/plugins-1.4.6")
if not root.exists():
    with tempfile.TemporaryDirectory(dir="runtime") as tmp:
        archive = pathlib.Path(tmp) / "plugin.zip"
        subprocess.run(["curl", "-fsSL", "--proto", "=https", "--retry", "3", "--max-time", "90",
                        f"https://grafana.com/api/plugins/{name}/versions/1.4.6/download", "-o", str(archive)], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != "c76c7d60dcfa452dba36a8e8ddb5bdfc01de3450b43b8a64646c5109253ddeb0":
            raise SystemExit("Unexpected Grafana plugin checksum")
        target = pathlib.Path(tmp) / "plugins"
        with zipfile.ZipFile(archive) as z:
            z.extractall(target)
        for path in [target, *target.rglob("*")]:
            path.chmod(0o755 if path.is_dir() else 0o644)
        target.rename(root)
PY
