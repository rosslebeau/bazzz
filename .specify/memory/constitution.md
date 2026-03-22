<!--
Sync Impact Report
- Version change: 1.0.0 → 2.0.0
- Modified principles:
  - II. Type Safety & Immutable State — removed Rust borrow-over-copy
    rule, added Swift 6 strict concurrency and Sendable guidance
  - III. Logging — removed web server stdout/rotating-file rule,
    replaced with os.Logger unified logging; updated performance
    logging examples from database queries to CloudKit operations
- Modified sections:
  - Technology Stack & Architecture — removed Rust/Axum backend,
    PostgreSQL, Docker Compose, Traefik; replaced with CloudKit
    public database; project is now a single iOS app, not a monorepo
- Added sections: None
- Removed sections: None
- Templates requiring updates:
  - .specify/templates/plan-template.md ✅ No updates needed —
    Constitution Check section is generic and filled per-plan
  - .specify/templates/spec-template.md ✅ No updates needed —
    spec template is principle-agnostic
  - .specify/templates/tasks-template.md ✅ No updates needed —
    task phases accommodate logging/testing/type-safety tasks
  - .specify/templates/checklist-template.md ✅ No updates needed —
    checklist is generated dynamically
  - .specify/templates/agent-file-template.md ✅ No updates needed —
    no outdated references
- Follow-up TODOs: None
-->

# Bazzz Constitution

## Core Principles

### I. Testing Correct Behavior

All significant app functions, modules, and interfaces MUST be
tested with unit tests. External sources MUST be mocked. All
user-facing behavior MUST be covered by automated tests that verify
the app works properly for users. Tests MUST target observable
behavior and outcomes, not implementation details.

- Every user-facing feature MUST have corresponding tests before
  it is considered complete.
- Tests MUST assert on what the user experiences: rendered output,
  navigation results, form submissions, error messages, and state
  transitions.
- A feature is not "done" until its tests pass in CI.

### II. Type Safety & Immutable State

Type safety ensures that data is and does what we expect, reducing
the need for tests that only verify basic assumptions. Immutable
state ensures consistency and prevents tangled execution paths
across interfaces.

- All CloudKit records and external data MUST be validated and
  typed at the boundary. Raw `CKRecord` field access MUST be
  wrapped in typed model conversions.
- State MUST be treated as immutable. Externally-visible functions
  MUST NOT mutate their inputs. Internally visible functions may
  only mutate inputs when significant performance improvement
  opportunities exist.
- Mutable state MUST NEVER be shared across interface boundaries
  (views, view models, services). Each interface receives its own
  copy or an immutable reference.
- Swift 6 strict concurrency MUST be enforced. All types crossing
  concurrency boundaries MUST conform to `Sendable`. Actor
  isolation MUST be used to protect mutable state that requires
  shared access.

### III. Logging

The app MUST have a high-quality logging system for development
debugging and performance monitoring.

- Logging MUST use the `os.Logger` unified logging system with
  a per-subsystem and per-category structure.
- Log entries MUST include level, source context (subsystem and
  category), and a human-readable message.
- Performance logging MUST be included: key operations (CloudKit
  fetches, saves, sync events, view rendering milestones) MUST
  log execution duration.
- Log levels (debug, info, notice, error, fault) MUST be used
  consistently and appropriately per Apple's unified logging
  conventions.
- Sensitive data (tokens, PII) MUST NEVER appear in log output.
  Use privacy-redacted interpolation for any user-identifiable
  values.

## Technology Stack & Architecture

Bazzz is an iOS app for tracking dog Baz's sleep and wake
times/windows.

**Platform**:
- Native iOS app, minimum deployment target iOS 26
- Swift 6 with strict concurrency enabled
- SwiftUI
- MVVM architecture with `@Observable`
- Swift Package Manager for dependency management

**Persistence & Sync**:
- CloudKit public database as the sole data store
- Single app-wide container shared across all devices
- No user authentication — all users can read and write
- CloudKit handles sync and conflict resolution

**Distribution**:
- Private distribution only (not published to the App Store)
- Installed exclusively on devices owned by the developer and
  their spouse

## Design Ownership

Design (visual, UX, interaction) is owned by aliceclebeau and is
handled outside of feature specifications. Specs and plans MUST NOT
include design decisions unless explicitly provided by the design
owner. Implementation MUST follow design artifacts supplied
separately.

## Governance

This constitution is the authoritative source of project principles.
It supersedes conflicting guidance found elsewhere.

- **Amendments** require documentation of the change, rationale,
  and a migration plan for any existing code that violates the
  new rule.
- **Versioning** follows semantic versioning:
  - MAJOR: Principle removed or redefined in a backward-incompatible
    way.
  - MINOR: New principle or section added, or existing guidance
    materially expanded.
  - PATCH: Clarifications, wording fixes, non-semantic refinements.
- **Compliance**: All PRs and code reviews MUST verify adherence to
  these principles. Violations MUST be resolved before merge.
- **Complexity justification**: Any deviation from these principles
  MUST be documented with a rationale and approved.

**Version**: 2.0.0 | **Ratified**: 2026-03-21 | **Last Amended**: 2026-03-21
