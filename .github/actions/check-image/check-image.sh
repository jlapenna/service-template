#!/usr/bin/env bash
# Build the committed service image without loading or publishing it, then
# optionally run a smoke script inside it.
#
#   check-image.sh [--revision SHA] [--dockerfile PATH] [--targets "a b"]
#                  [--smoke PATH]
#
# Run it from the repository root. BUILDKIT_ADDRESS selects a BuildKit daemon;
# without it the current Buildx builder is used, so the same command works on
# a workstation.
#
# The smoke script runs as a build step on top of the image: its filesystem,
# environment, working directory and user are the image's. It gets no network,
# a read-only checkout of the commit at /checkout and an empty writable
# directory at /fixture. Its arguments are the revision followed by the
# image's ENTRYPOINT and CMD, so a service is started with:
#
#   revision=$1; shift; "$@" & ...
#
# A build step cannot make the image's own filesystem read-only. Homelab runs
# the container read-only and refuses a deploy whose /healthz does not answer.
set -euo pipefail

die() {
  echo "check-image: $*" >&2
  exit 1
}

revision="$(git rev-parse HEAD)"
dockerfile=Dockerfile
targets=""
smoke=""
while (($#)); do
  case "$1" in
    --revision) revision="${2:?}"; shift 2 ;;
    --dockerfile) dockerfile="${2:?}"; shift 2 ;;
    --targets) targets="${2-}"; shift 2 ;;
    --smoke) smoke="${2-}"; shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done
[[ "$revision" =~ ^[0-9a-f]{40}$ ]] || die "not a full commit: ${revision}"
[[ -f "$dockerfile" ]] || die "no ${dockerfile} in the checkout"

work="$(mktemp -d)"
builder=""
cleanup() {
  [[ -z "$builder" ]] || docker buildx rm "$builder" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

if [[ -n "${BUILDKIT_ADDRESS:-}" ]]; then
  builder="check-image-$$"
  docker buildx create --name "$builder" --driver remote "$BUILDKIT_ADDRESS" >/dev/null
  export BUILDX_BUILDER="$builder"
fi

# The last exec-form ENTRYPOINT and CMD, as Docker would start the image.
exec_form() {
  grep -E "^$1 +\[" "$dockerfile" | tail -n 1 | sed -E "s/^$1 +//" | jq -ce 'arrays' 2>/dev/null || echo '[]'
}

jq -n --arg dockerfile "$dockerfile" --arg revision "$revision" --arg targets "$targets" '
  {context: ".", dockerfile: $dockerfile, args: {SOURCE_REVISION: $revision},
   output: ["type=cacheonly"]} as $image
  | {target: ({image: $image}
      + ([$targets | splits("[ ,]+") | select(. != "")
          | {key: ("stage-" + .), value: ($image + {target: .})}] | from_entries))}
  | .group = {default: {targets: (.target | keys)}}' >"$work/bake.json"

if [[ -n "$smoke" ]]; then
  [[ -x "$smoke" ]] || die "the smoke script ${smoke} is missing or not executable"
  # The committed files without .dockerignore, which would hide the tests.
  mkdir "$work/checkout"
  git archive "$revision" | tar -x -C "$work/checkout"
  find "$work/checkout" -name '*.dockerignore' -delete
  command="$(jq -cn --arg smoke "/checkout/$smoke" --arg revision "$revision" \
    --argjson entrypoint "$(exec_form ENTRYPOINT)" --argjson cmd "$(exec_form CMD)" \
    '[$smoke, $revision] + $entrypoint + $cmd')"
  cat >"$work/Dockerfile" <<EOF
FROM image
RUN --network=none --mount=type=bind,from=checkout,target=/checkout --mount=type=tmpfs,target=/fixture ${command}
EOF
  jq --arg work "$work" '
    .target.smoke = {context: $work, dockerfile: ($work + "/Dockerfile"),
      contexts: {image: "target:image", checkout: ($work + "/checkout")},
      output: ["type=cacheonly"]}
    | .group.default.targets += ["smoke"]' "$work/bake.json" >"$work/smoke.json"
  mv "$work/smoke.json" "$work/bake.json"
fi

docker buildx bake --allow="fs.read=$work" --progress plain --file "$work/bake.json"
echo "Checked the image for ${revision}${smoke:+, including ${smoke}}."
