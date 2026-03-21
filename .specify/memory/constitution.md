<!--
Sync Impact Report
- Version change: [template] → 1.0.0 (initial ratification)
- Added principles:
  - I. Testing Correct Behavior
  - II. Type Safety & Immutable State
  - III. Logging
- Added sections:
  - Technology Stack & Architecture
  - Design Ownership
- Removed sections: None (initial version)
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

- All API responses and external data MUST be validated and typed
  at the boundary.
- State MUST be treated as immutable. Externally-visible functions
  MUST NOT mutate their inputs. Internally visible functions may
  only mutate inputs when significant performance improvement
  opportunities exist.
- Mutable state MUST NEVER be shared across interface boundaries
  (components, modules, services). Each interface receives its own
  copy or an immutable reference.
- Rust code MUST avoid copying data for temporary access, and
  instead borrow the data. Copy only when truly needed: long-term
  access to a snapshot of the data, mutating it into another
  pipeline or usage, etc.

### III. Logging

The app MUST have a high-quality logging system for development
debugging and performance monitoring.

- Web server logs MUST be written to both stdout and a rotating
  file set.
- Log entries MUST include timestamp, level, source context, and
  a human-readable message.
- Performance logging MUST be included: key operations (database
  queries, API calls, rendering milestones) MUST log execution
  duration.
- Log levels (debug, info, warn, error) MUST be used consistently
  and appropriately.
- Sensitive data (passwords, tokens, PII) MUST NEVER appear in
  log output.

## Technology Stack & Architecture

Bazzz is a monorepo for all parts of a dog sleep/wake tracking app.

**Frontend (iOS)**:
- Native iOS app, minimum deployment target iOS 26
- Swift 6, SwiftUI
- MVVM architecture with `@Observable`
- Swift Package Manager for dependency management

**Backend**:
- Rust web server using Axum (no server-rendered frontend)
- PostgreSQL for persistent storage
- Docker Compose bundles the server and database
- Traefik for development network routing

**Monorepo Layout**: iOS app and backend server coexist in the same
repository. Each component has its own build toolchain and test suite.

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

**Version**: 1.0.0 | **Ratified**: 2026-03-21 | **Last Amended**: 2026-03-21
