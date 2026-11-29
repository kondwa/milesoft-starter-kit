# ADR-003 — Backend isolation

**Status** — Approved by the project owner on 2026-11-27 during Phase 2 clarification.

Each product and environment uses a separate Firebase project. Service credentials, security configuration and user data are scoped to that project. Phase 2 verification uses isolated test identities and emulator projects. The technical plan will specify configuration and verify that an environment mismatch prevents initialization.
