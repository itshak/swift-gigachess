## ADDED Requirements

### Requirement: Automated upstream release synchronization
The pipeline SHALL detect stable non-yanked Rust releases, prepare a reproducible pinned upgrade and require compatibility and correctness gates before publishing a corresponding Swift release.

#### Scenario: Compatible upstream version
- **WHEN** a new stable Rust release is detected
- **THEN** a deduplicated upgrade is tested against the ABI, API and full acceptance matrix before Swift publication

#### Scenario: Incompatible upstream version
- **WHEN** a new release breaks an ABI or API gate
- **THEN** the upgrade remains unmerged with actionable diagnostics and no public version is published

### Requirement: Verified semantic package release
The pipeline SHALL publish a semantic Swift package tag only after the final artifact URL, checksum, supported slices and fresh external consumer build have been verified.

#### Scenario: Repeat or failure
- **WHEN** the release workflow is repeated or interrupted
- **THEN** already published assets remain unchanged and recovery does not create duplicate or broken semantic releases
