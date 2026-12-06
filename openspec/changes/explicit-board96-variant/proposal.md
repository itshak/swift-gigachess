# Explicit variant construction
Experimental follow-up to the pending Board96 migration. Use the existing
checked Rust-backed portable codec to construct a Board with explicit
standard/chess960 identity. No native ABI or dependency pin change; this
is a cold allocating convenience, not a hot-path operation. Rust 0.4.0
may later expose a direct FFI wrapper. Test the shared explicit variant
vectors. Do not publish or merge either migration without owner approval.
