# ADR-002 — Private package distribution through OnePub

The owner selected OnePub for private MileSoft package distribution and
confirmed that registry verification remains in scope for internal v0.3.0.
This decision records the target and the required consumer evidence.

First-party package manifests declare the same private hosted source for
all MileSoft dependency edges. Public dependencies resolve through pub.dev.
Package metadata identifies the private publication destination. Consumers
authenticate to OnePub and resolve pinned release versions from outside the
workspace without overrides. Record the resolved lockfile and public API
smoke test as release evidence.

Use the package-specific MIT licences approved in ADR-013 and retain
applicable dependency notices. [Owner self-review](solo-maintainer-release-governance.md#internal-self-review)
is sufficient for internal OnePub use. External distribution requires
independent review. Successful consumer verification and explicit
publication authorization remain release conditions.
