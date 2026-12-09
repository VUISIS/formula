# Maintenance notes

Notes for maintainers: dependency workarounds, known issues and open tasks.
Last updated 2026-12-08 (upgrade to .NET 8/10/11, Z3 5.5.0, Antlr 4.13.1).

## Toolchain

| Component | Version | Notes |
|---|---|---|
| .NET target frameworks | net8.0, net10.0, net11.0 | Building all targets needs the .NET 11 SDK; running a target needs its runtime. |
| Z3 (`Microsoft.Z3`) | 5.5.0 | From the Z3 GitHub release through a local NuGet feed, see below. |
| Antlr (`Antlr4.Runtime.Standard`) | 4.13.1 | Parser in `Src/Core/API/Parser` generated with the 4.13.1 tool. |

## Z3 package

Z3 has not published a release to nuget.org since 4.12.2 (checked 2026-12-08). The 4.12.2
package only ships native libraries for win-x64 and osx-x64, so it cannot be used on Linux or
Apple Silicon. Every Z3 GitHub release, however, includes a complete NuGet package
(`Microsoft.Z3.<version>.nupkg`) with natives for win/linux/osx on x64 and arm64.

The build therefore uses a local feed:

- `nuget.config` adds the source `Ext/Z3/nuget` and maps the package id `Microsoft.Z3` to it
  (all other packages come from nuget.org).
- `Bld/fetch-z3.sh` downloads the release package into `Ext/Z3/nuget` and verifies its SHA-256.
  `Ext/Z3/` is gitignored, so the package is never committed.
- Restore fails with `NU1301` (local source does not exist) or `NU1101` (package not found)
  if the script has not been run.

### Setting it up by hand (e.g. Windows without bash)

1. Download `Microsoft.Z3.5.5.0.nupkg` from
   <https://github.com/Z3Prover/z3/releases/tag/z3-5.5.0>.
2. Optionally verify it: SHA-256 `363adc26030acc8e7d7ea50beff529aa31610dd19eb4116646dde395e1255619`
   (`shasum -a 256 <file>` on macOS, `Get-FileHash <file>` in PowerShell).
3. Put it in `Ext/Z3/nuget/` at the repository root (create the folder).
4. Build as usual. If an older Z3 was restored before, run `dotnet nuget locals all --clear`
   or delete `~/.nuget/packages/microsoft.z3/5.5.0` first.

### Moving to a newer Z3

1. Pick the release on <https://github.com/Z3Prover/z3/releases> and note the `sha256:` digest
   GitHub shows for `Microsoft.Z3.<version>.nupkg`.
2. Update `Z3_VERSION` and `Z3_SHA256` in `Bld/fetch-z3.sh`, the `Microsoft.Z3` version in
   `Src/Core/Core.csproj`, and `z3Version`/`z3Hash` in `formula.nix` (SRI form:
   `sha256-` + base64 of the digest); run the script and the tests.

### When Z3 publishes to nuget.org again

Check with `curl -s https://api.nuget.org/v3-flatcontainer/microsoft.z3/index.json`. If the new
package contains `runtimes/{linux-x64,osx-arm64,...}/native` (list it with `unzip -l`), remove the
`z3-local` source and its `packageSourceMapping` entry from `nuget.config`, the CI "Fetch Z3"
steps, `Bld/fetch-z3.sh`, and the Z3 section of the README.

## Nix build

`flake.nix` exposes the CLI as `packages.<system>.default` (and `defaultPackage` for older Nix);
`formula.nix` builds `Src/CommandLine/CommandLine.csproj` for net10.0 with the .NET 10 SDK and
runtime from nixpkgs, for x64 or ARM64 depending on the host.

- **NuGet lock:** `deps.json` pins every NuGet package except Z3. Regenerate it whenever a
  `PackageReference` changes: `nix build .#default.fetch-deps && ./result deps.json`.
- **Z3:** `formula.nix` fetches the GitHub release package by URL and hash (`z3Version`/`z3Hash`;
  the hash is the SHA-256 from `Bld/fetch-z3.sh` in SRI form). The Nix build replaces the repo's
  NuGet sources with its own offline source, so Z3 is provided through `buildInputs`. For
  `fetch-deps`, which keeps `nuget.config`, the package is also copied into `Ext/Z3/nuget`.
- **Verified (2026-12-08):** builds with 0 warnings and solves models on aarch64-darwin
  (native Nix 2.36) and on aarch64-linux and x86_64-linux (in Docker). x86_64-darwin is untested.

Without a local Nix install (or to build for Linux from a Mac), the Linux build can be checked in Docker. On macOS the Docker VM
emulates x86_64, so both Linux systems can be built:

```bash
docker run -d --name formula-nix -v formula-nix-store:/nix -v "$PWD":/src -w /src nixos/nix sleep infinity
docker exec formula-nix sh -c 'printf "experimental-features = nix-command flakes\nsandbox = false\nfilter-syscalls = false\nbuild-users-group =\n" >> /etc/nix/nix.conf; git config --global --add safe.directory /src'
docker exec formula-nix nix build -L .#defaultPackage.aarch64-linux
docker exec formula-nix nix build -L --option extra-platforms x86_64-linux .#defaultPackage.x86_64-linux
```

`build-users-group =` makes builds run as root: as the unprivileged `nixbld` user the .NET CLI
fails in this container with `IOException ... 'NuGet-Migrations'`. The flake only sees files
known to git, so `git add` new files before building.

## Known issues and workarounds

### Z3 .NET binding: `ConstructorList` finalizer crash

- **Symptom:** the process (in practice the xUnit test host) dies with no managed exception at a
  random point after a few solves. A .NET crash report
  (`DOTNET_DbgEnableMiniDump=1 DOTNET_EnableCrashReport=1`) shows the crash in
  `Microsoft.Z3.ConstructorList.Finalize()` on the GC finalizer thread.
- **Cause (Z3 5.5.0 binding, `src/api/dotnet/ConstructorList.cs`):** the finalizer calls
  `Native.Z3_del_constructor_list(Context.nCtx, NativeObject)` without checking that the context is
  still alive. Every other wrapper (`AST`, `Solver`, `Constructor`, ...) takes `lock (Context)` and
  checks `Context.nCtx != IntPtr.Zero` first. `Context.MkDatatypeSorts` creates these objects as
  temporaries. If the GC finalizes the owning `Context` before them, `nCtx` is zero and native
  code dereferences a null context.
- **Why it hits Formula:** Formula never disposes its Z3 contexts (nothing calls
  `Solver.Dispose()`), so each finished solve leaves a context to the GC, which finalizes it
  together with its leftover `ConstructorList`s in arbitrary order.
- **Workaround:** `Src/Core/Solver/TypeEmbedding/TypeEmbedder.cs` runs
  `GC.Collect(); GC.WaitForPendingFinalizers();` right after `MkDatatypeSorts`, so the temporaries
  are finalized while the context is still reachable. Cost: one full GC per solver set-up.
- **To do:** report this upstream (Z3Prover/z3) with a fix that guards the finalizer like
  `Constructor`'s. Once a fixed Z3 is used, the workaround can be removed.

### Z3 5.x removed `core.minimize_partial`

`Solver.CreateContextAndSolver` used to set this solver parameter; Z3 5.x rejects it as unknown.
It was removed and Z3's default core handling is used. The closest remaining option,
`core.minimize`, performs full (more expensive) core minimisation and was deliberately not used.
Unsat-core output may differ slightly from older releases.

### Interactive prompt needs a terminal

On macOS the CLI starts an interactive prompt that reads keys directly and throws
`InvalidOperationException` when input is piped. Use `-noninteractive` for scripted runs.

## Open tasks

- [ ] **Run CI on Linux and Windows.** The upgrade was only built and tested on macOS ARM64.
- [ ] **Nix CI job.** `build.yml` still uses `cachix/install-nix-action@v22` and installs .NET
      SDKs the Nix build does not need. The flake itself builds locally on macOS and Linux.
- [ ] **Report the Z3 `ConstructorList` finalizer bug upstream** (see above).
- [ ] **Dispose Z3 contexts deterministically.** `Solver.Dispose()` is never called; results keep
      their solver alive for `extract`. Disposing when a task or result is discarded would free
      native memory early. With the binding bug above, the context must outlive the pending
      `ConstructorList` finalizers.
- [ ] **Projects outside `CommandLine.sln`.** Debugger (Avalonia 11 previews) and
      InteractiveKernel (needs the `Src/Kernel/jupyter-core` submodule) still target net6.0 and
      were not updated or built.
- [ ] **macOS CI step `Copy to Liblibz3 MacOS`** and the `LD_LIBRARY_PATH` / `DYLD_LIBRARY_PATH`
      exports in `dotnet.yml` are probably no longer needed: the tests now find the Z3 natives
      without them. Remove after CI confirms.
- [ ] **NuGet tool packages.** `dotnet pack` was not re-tested; the pack items in
      `CommandLine.csproj` point at `net8.0` outputs.
- [ ] **xUnit v3.** Tests use xUnit 2.9.3 (latest v2); moving to `xunit.v3` needs test-code changes.
