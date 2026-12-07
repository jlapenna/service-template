# Agent guide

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
