# ADR — Solo Maintainer Release Governance

**Status** — Approved by the project owner on 2026-11-27. GitHub configuration and enforcement verification are pending.

## Context

The starter kit currently has one maintainer. GitHub requires one approving review on `main`, and the release evidence calls for independent approval and licence review. The [risk-based quality amendment](internal-release-quality.md) supersedes separate PR-head attestation with a consolidated version-bound owner review for eligible internal releases. The maintainer needs a review process that can operate with one person while preserving the controls in [Constitution VI, VII and XII](../../.specify/memory/constitution.md) and the failed-check merge gate in [SRS DEV-004](../requirements/SRS.md).

## Decision

- For internal, non-production pre-1.0 releases, allow the project owner to record a consolidated version-bound self-review. Identify the owner, release version, source revisions and supporting PR, CI and acceptance evidence, unresolved findings and disposition. Reassess material changes to scope or evidence.
- Require a separate licence finding in the review record for added or changed third-party dependencies. Record when there are no dependency changes. Unknown or incompatible terms remain a release blocker until the owner records their disposition.
- Keep PRs into `main`, the required **Phase 0 quality** check from GitHub Actions and administrator enforcement. Preserve all required tests, builds, scans and acceptance criteria. Keep the controlled failing-check demonstration and subsequent passing cleanup run. An owner self-review is recorded as such in the PR and release evidence.
- For public beta, external distribution and production releases, require independent review of applicable changes to security and access controls, credential handling, payment or entitlement integrity, deployment, distribution and licensing policy. Hold the affected release if the required review is unavailable.
- Require the owner to authorize each release against its exact source SHA. Tagging, publication and deployment require separate authorization. External distribution remains subject to ADR-002, ADR-013 and the applicable consumer verification.

## Internal self-review

The owner approved this policy on 2026-11-30 for Phase 2 and subsequent
internal pre-1.0 releases. Independent review is optional for these
releases, including changes to security and access controls, credential
handling, and private OnePub distribution to the internal development
audience. The owner records a consolidated self-review for each
candidate. There is no cumulative independent-review requirement at
the end of internal development. Public beta, external distribution
and production reviews are triggered by their release class.

Owner self-review increases the risk of missed defects. Keep required
CI, effective merge controls, applicable security and licence evidence,
finding dispositions, and explicit release authorization against the
exact source SHA. Apply applicable legal obligations and release-class
security and payment integrity gates.

## Adoption and verification

In GitHub **Settings → Branches**, edit the classic rule for `main`. Keep **Require a pull request before merging** enabled and turn off its **Require approvals** option. Keep **Require status checks to pass before merging**, **Phase 0 quality** from GitHub Actions, **Require branches to be up to date before merging**, conversation resolution and **Do not allow bypassing the above settings**. Keep force pushes and branch deletion disabled. [GitHub branch protection settings](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/managing-a-branch-protection-rule)

The classic approval setting applies to the whole branch. The owner must enforce the independent-review requirement for changes subject to the applicable public, external distribution or production release gate. Record the eligible self-review in the consolidated release report, then link it from the acceptance record. If independent review must be enforced by GitHub for the excluded changes, agree a scoped enforcement mechanism before disabling the branch-wide approval option.

Verify the saved classic protection and active rulesets, then demonstrate that a failed mandatory check blocks a normal merge without bypass. Record the owner review only after the candidate's applicable acceptance evidence is complete.

This decision addresses the review approval requirement. T034, controlled failure evidence and any other incomplete release criteria still require their own evidence.
