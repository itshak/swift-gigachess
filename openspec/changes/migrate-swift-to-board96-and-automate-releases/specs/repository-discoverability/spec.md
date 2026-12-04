## ADDED Requirements

### Requirement: Official branding and accurate discoverability
The repository SHALL use the official GigaChess logo and accurate, searchable metadata identifying its Swift package, Apple platforms and native Rust chess library features.

#### Scenario: Visitor discovers the repository
- **WHEN** a developer views the repository or searches for Swift chess libraries
- **THEN** the description, relevant topics, logo, README installation example and release information accurately communicate supported features and versions

### Requirement: Reproducible performance presentation
The README SHALL report measured performance with documented benchmark conditions and relevant limitations rather than unsupported superiority claims.

#### Scenario: New engine release
- **WHEN** performance evidence is refreshed for a release
- **THEN** public results identify versions, workloads and methodology and disclose regressions or uncertainty
