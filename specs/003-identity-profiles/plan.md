# Implementation plan — Identity and Profiles

**Branch** — `codex/phase-2-identity-profiles` · **Date** — 2026-11-27 · [Specification](spec.md)

## Summary

Deliver provider-neutral identity and profiles in the existing showcase. The host selects a fake or Firebase adapter. Keep the backend independently testable and obey ADR-003 and ADR-004.

## Technical Context

Retain Flutter 3.50.0 and Dart 3.14.0. Use BLoC/Cubit for session and forms, GoRouter at the host, FlutterFire Auth, Firestore and Functions, and TypeScript strict mode on proposed Node 22 second-generation Functions. Verify exact package constraints against both target builds before adding lockfile pins. Constructor injection is sufficient. Use Firebase-managed sessions and Firestore for profiles and deletion workflows. Android and web are the reference targets. Apple and iOS are deferred for v0.3.0 as approved. The showcase targets deletion completion within 24 hours under recoverable conditions. Keep worker batches, attempts per invocation and queries bounded.

## Constitution Check

| Gate | Design review |
| --- | --- |
| I–V, IX | Approved Phase 2 scope and ADR-003/004. Build only demonstrated packages with inward dependencies. Firebase-managed Google collision behavior is approved. Real provider evidence remains a release gate. |
| VI | Write failing tests first for business behavior and regression tests for defects. Target 80% or higher shared business-logic coverage. Use unit, widget, port contract, emulator, platform and manual evidence. |
| VII–VIII | Derive identity at the service boundary, deny direct client writes, use the callable transaction guard and live identity check to prevent profile recreation after deletion, keep tokens in the SDK, isolate projects, minimize operational records. Billing is outside scope. |
| X–XI | Reuse shared UI, host localization and accessibility criteria. Bound background work and preserve retries and recovery. |
| XII | Retain required CI, previous tests, catalogue and builds. Review dependencies and licences, verify consumers, and keep publication disabled. |

## Project Structure

| Path | Responsibility |
| --- | --- |
| packages/milesoft_auth | Identity and session contracts, auth use cases, separate presentation entry point |
| packages/milesoft_profile | Profile and deletion contracts, use cases, separate presentation entry point |
| packages/milesoft_firebase | Firebase implementations with host-injected initialized SDK clients |
| backend/firebase | Demo emulator config, deny-by-default rules and Functions |
| apps/showcase | Fake default, emulator opt-in, localized copy, routes and reference integration |
| tool/check_workspace_dependencies.dart | Extend architecture checks to enforce package and sublibrary edges |

Auth and profile domain/application import core only. Presentation additionally imports Flutter, flutter_bloc and milesoft_ui. Firebase imports core and domain entry points. The host imports public boundaries and owns composition and GoRouter. Profile takes session scope from the host without importing auth. Existing UI and core APIs stay compatible. Inject typed localized copy with callbacks from the showcase ARB catalogue. No future localization package is required.

## Complexity Tracking

One private scheduled worker is proposed for durable retries and retention. No constitution exception is proposed. See [research](research.md), [data model](data-model.md), [contracts](contracts/identity-profile.md) and [verification](quickstart.md) for design and evidence.

## Delivery and recovery

Generate ordered tasks in 02.05 and run consistency review in 02.06. Tie each later increment to its tests and evidence. Deploy only after separate authorization. Prefer additive schema changes and additive callables, with rules verified against both supported client revisions before rollout. Disable the showcase entry point or revert the host if needed. Preserve pending write blocks and keep deletion jobs processing through a server rollback. Use a forward fix if rollback would weaken authorization or strand jobs.
