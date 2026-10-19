# Repository guidelines

Keep the decoder library in `src/`, CLI in `app/`, native FFI in `cbits/`, and
fixture generators in `tools/fixtures/`. Preserve the core and CLI suites in
`test/`; fixtures use the public test scalar 1 and must never include real keys
or production logs.

Use `nix develop` for the locked stable toolchain. Run `./scripts/check.sh` to
build and execute the core and CLI tests, plus Nix formatting and shell checks.
For Haskell changes, `cabal test --test-show-details=direct` is also available.
Update `nix/package.nix` when the Cabal dependency manifest changes; keep that
manifest evaluable without import-from-derivation. Preserve existing licenses.

The separate NUR repository packages this project's fixed Git commit and source
hash. Push source changes here before updating its package pin. Do not copy
the source back into the NUR or machine configuration repositories.
