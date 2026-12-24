#!/usr/bin/env bash
# Exercise check-image.sh against a fixture service, with the current builder.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-image.sh"
repo="$(mktemp -d)"
log="$repo.log"
trap 'rm -rf "$repo" "$log"' EXIT
cd "$repo"
git init -q
git config user.name 'Service template CI'
git config user.email 'service-template-ci@users.noreply.github.com'
printf 'test\n' >.dockerignore
mkdir -p test
# renovate: datasource=docker depName=busybox
busybox_version=1.38
cat >Dockerfile <<EOF
FROM busybox:${busybox_version} AS test
RUN test ! -e /broken
FROM busybox:${busybox_version}
ARG SOURCE_REVISION
ENV SOURCE_REVISION=\$SOURCE_REVISION
RUN mkdir -p /srv/app /srv/state /srv/other /data && chown 65534:65534 /srv/app /srv/state /srv/other /data
USER 65534:65534
ENTRYPOINT ["echo", "two words"]
CMD ["serve"]
EOF
cat >test/smoke.sh <<'EOF'
#!/bin/sh
set -eux
test "$1" = "$SOURCE_REVISION"
shift
test "$("$@")" = 'two words serve'
test "$(id -u)" = 65534
test -f /checkout/test/smoke.sh
touch /fixture/state
! wget -q -T 2 -O /dev/null http://1.1.1.1
# The image's files are read-only even where its user owns them.
! touch /srv/app/written
touch /srv/state/written /data/written /tmp/written
grep -q localhost /etc/hosts
EOF
chmod +x test/smoke.sh
git add .
git commit -qm fixture

rejects() {
  if "$check" "$@" >"$log" 2>&1; then
    echo "check-image accepted: $*" >&2
    exit 1
  fi
  grep -q "$expected" "$log"
}

"$check" --targets test --smoke test/smoke.sh --writable '/srv/state /data'
expected='Read-only file system' rejects --smoke test/smoke.sh --writable '/srv/other,/data'
expected='Read-only file system' rejects --smoke test/smoke.sh --writable /srv/state
expected='takes absolute paths' rejects --smoke test/smoke.sh --writable srv/state
expected='missing or not executable' rejects --smoke test/absent.sh
expected='not a full commit' rejects --revision main
printf '#!/bin/sh\necho smoke-failed\nexit 1\n' >test/smoke.sh
sed -i 's/test ! -e/test -e/' Dockerfile
git commit -qam broken
expected='smoke-failed' rejects --smoke test/smoke.sh
expected='test -e /broken' rejects --targets test
echo 'check-image accepts a working image and rejects broken ones.'
