# Agent guide

Read [README.md](README.md) first.

- **Live on merge:** `service-publish.yml`, `template-validation.yml` and the
  actions in `.github/actions/` run from `main` in every consumer repository.
  Keep their inputs and outputs backward compatible.
- **Delivered by tag:** changes under `template/` and `copier.yml` reach a
  consumer through a version tag and a Renovate pull request. Do not add Copier
  tasks, migrations or extensions.
- **Checks:** there is no setup step. Commit, then render the profile you
  changed with the matching `uvx copier copy --defaults --vcs-ref HEAD ...`
  command from [ci.yml](.github/workflows/ci.yml) and run `actionlint` in the
  result. For the image check run `.github/actions/check-image/test.sh`.

<!-- fleet-onboard:begin -->

## Agent fleet membership

This repository is a member of the Agent LCARS fleet. The fleet's conventions
live in [jlapenna/agent-lcars](https://github.com/jlapenna/agent-lcars) and are
deliberately not restated here. Headless dispatches read the shared contract
from the file exported as `$AGENT_PROTOCOL_PATH`; interactive authors can
consult Agent LCARS's `docs/` for the dispatch, credential, and
published-workflow contracts. Do not copy the shared protocol into this repo.

Git safety and PR delivery follow the `worktree-hygiene` and `land-pr`
skills in the public [jlapenna/repo-tools](https://github.com/jlapenna/repo-tools) plugin. Do not
mirror their bodies locally; use the `repo-*` commands they describe. Keep
the primary checkout clean on `main`, author in a linked worktree, and run
this repository's own setup step in every new worktree before trusting its
hooks. Fleet `fleet-*` commands come from the fleet-tools package in
jlapenna/agent-lcars; hooks guard every invocation with `command -v`, so a
machine without the package degrades quietly.

Required checks on `main` are declared in Homelab's `terraform/github_rulesets.tf`
and applied by the Homelab executor, never by hand in the GitHub UI.

<!-- fleet-onboard:end -->

<!-- repo-tools:begin -->

## Shared repository conventions

Git safety and pull-request delivery follow two skills published by
[jlapenna/repo-tools](https://github.com/jlapenna/repo-tools):

- [worktree-hygiene](https://github.com/jlapenna/repo-tools/blob/main/plugins/repo-tools/skills/worktree-hygiene/SKILL.md) before any
  git-mutating command: author in a linked worktree, never in the primary
  checkout or on `main`.
- [land-pr](https://github.com/jlapenna/repo-tools/blob/main/plugins/repo-tools/skills/land-pr/SKILL.md) to carry a change through commit, push, CI,
  review, protected merge, and cleanup.

Do not mirror their bodies locally; load them from the plugin and use the
`repo-*` commands they describe. Repository-specific policy (check names,
deployment rules) stays in this file outside this section.

<!-- repo-tools:end -->
