# Homelab service template

Use Copier for the shared repository files and the repo-tools
[service-repo skill](https://github.com/jlapenna/repo-tools/blob/main/plugins/repo-tools/skills/service-repo/SKILL.md)
for the production contract. The shared publish and template-validation
workflows, along with the `check-image`, `copier-conformance` and `gitleaks`
actions, run from this repository's `main`. Repository validation
uses Agent LCARS's published workflow. The Agent LCARS auto-merge caller is not
part of this template: `repo-adopt --with agent-automerge` from
[repo-tools](https://github.com/jlapenna/repo-tools) owns it in every
repository, and the template excludes its path so `copier update` leaves it
alone. The public publish workflow
supports both public and private callers. Homelab owns the publisher runner,
the build and promotion script, and the health-gated deploy controller.

Automatic publishing follows successful CI for the current `main` revision.
Manual dispatch from `main` is available for operator recovery without a
successful CI run.

## New repository

```sh
copier copy https://github.com/jlapenna/service-template.git /path/to/repo
```

Fill in the application-specific CI steps, image build and entry point, declare
the repository's Protect main ruleset in Homelab (`terraform/README.md` there),
and provision the existing Homelab service and publish lane through their
owning workflows. Add the auto-merge caller with
`repo-adopt --with agent-automerge --automerge-runner <lane>` from repo-tools
v5.3.0 or later. Set `deploys_container=false`
for a client repository that shares the repository checks.

## Existing repository

1. Render with the existing workflow names, runner labels and deployment inputs.
   Set `scaffold_application=false` to keep the application's Dockerfile and CI.
   Set `dockerfile` if the existing Dockerfile uses a custom path. Use
   `image_check=standalone` for an existing standalone image check or
   `image_check=called` if CI calls it and requires its result.
   Its job runs on the repository's Homelab
   [image check lane](https://github.com/jlapenna/homelab/blob/main/docs/k3s.md#image-check-lanes),
   `<service>-image-ci` by default. Deploy that lane before merging the
   workflow, or its jobs wait for a runner that does not exist. A public
   repository sets `image_check_runner=ubuntu-latest`, where minutes are free.
2. Keep the repository's guide and incorporate the rendered service convention
   section. Keep local Renovate configuration and extend the shared
   `github>jlapenna/repo-tools//renovate-preset`.
3. Commit `.copier-answers.yml` with the rendered changes. Check the pull
   request's job names against the repository ruleset and verify publication
   and deployment on the main revision after adoption.

## Image checks

[`check-image`](.github/actions/check-image/action.yml) builds the Dockerfile
at the pull request's revision. `targets` builds extra stages first, such as
one that runs the unit tests. `smoke` names a script to run inside the built
image. The image's files are read-only to it, as they are in the container
Homelab runs; `writable` names the paths that stay writable, such as a state
folder the image creates. The check publishes nothing and needs only BuildKit, because the
Homelab lanes have no Docker daemon: do not add `docker run` or `docker build`
steps to a private repository's workflows.

Run the same check on a workstation from the service repository, after
committing:

```sh
/path/to/service-template/.github/actions/check-image/check-image.sh --smoke test/smoke-image.py
```

The header of [`check-image.sh`](.github/actions/check-image/check-image.sh)
describes what the smoke script receives.

Every main revision that passes template validation receives a version tag. Renovate uses the answers file
to run `copier update` and send template updates through the consumer's existing
checks. Keep this template free of tasks, migrations and custom extensions so
updates work on Mend-hosted Renovate.

The required `validate / repository validation` check renders the template at
the repository's pinned `.copier-answers.yml` revision. It reports missing or
changed template files and checks only the managed section of `AGENTS.md`.
Copier's `_skip_if_exists` paths, including the seeded application CI and
Dockerfile, are owned by the service repository. Change shared content here
and let Renovate deliver it to the consumers.
