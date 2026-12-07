# Homelab service template

Use Copier for the shared repository files and the repo-tools
[service-repo skill](https://github.com/jlapenna/repo-tools/blob/main/plugins/repo-tools/skills/service-repo/SKILL.md)
for the production contract. The shared publish workflow, Gitleaks action and
Terraform action run from this repository's `main`. Repository validation and
auto-merge use Agent LCARS's published workflows. The public publish workflow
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
owning workflows. Set `deploys_container=false`
for a client repository that shares the repository checks.

## Existing repository

1. Render with the existing workflow names, runner labels and deployment inputs.
   Set `scaffold_application=false` to keep the application's Dockerfile and CI.
   Set `dockerfile` if the existing Dockerfile uses a custom path. Use
   `image_check=standalone` for an existing standalone image check or
   `image_check=called` if CI calls it and requires its result.
2. Keep the repository's guide and incorporate the rendered service convention
   section. Keep local Renovate configuration and extend the shared
   `github>jlapenna/repo-tools//renovate-preset`.
3. Commit `.copier-answers.yml` with the rendered changes. Check the pull
   request's job names against the repository ruleset and verify publication
   and deployment on the main revision after adoption.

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
