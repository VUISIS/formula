# FORMULA 2.0 - Formal Specifications for Verification and Synthesis
[![build](https://github.com/VUISIS/formula-dotnet/actions/workflows/build.yml/badge.svg)](https://github.com/VUISIS/formula-dotnet/actions/workflows/build.yml)

## Building and running FORMULA
### Dotnet Tool Install
To install Formula 2.0 as a dotnet tool, run

For x64
```bash
$ dotnet tool install --global VUISIS.Formula.x64 
```

For arm64
```bash
$ dotnet tool install --global VUISIS.Formula.ARM64 
```

Tool Command
```bash
Note: For Linux and MacOS, you may need to add the dotnet tools path to the system path.
$ formula
```

### With Nix flakes (macOS/Linux)
To build and run the command line interpreter with Nix flakes, run

```bash
$ nix run github:VUISIS/formula-dotnet
```

### With .NET on x64 or Apple Silicon ARM64
FORMULA targets net8.0, net10.0 and net11.0, so building all targets requires the .NET 11 SDK
(or newer). Running a given target requires its matching .NET runtime.

FORMULA uses Z3 5.5.0, which is not published on nuget.org. Before the first build, download the
official Z3 NuGet package from the Z3 GitHub release into the local feed `Ext/Z3/nuget`
(configured in `nuget.config`) by running, from the repository root:

```bash
$ ./Bld/fetch-z3.sh
```

Without bash (e.g. on Windows), do the same by hand: download `Microsoft.Z3.5.5.0.nupkg` from the
[Z3 5.5.0 release](https://github.com/Z3Prover/z3/releases/tag/z3-5.5.0) and save it in
`Ext/Z3/nuget/` (create the folder). If an older Z3 was restored before, clear it with
`dotnet nuget locals all --clear`. Why this is needed, how to move to a newer Z3, known issues and
open maintenance tasks are described in [MAINTENANCE.md](MAINTENANCE.md).

To build the command line interpreter, run the following commands from Src/CommandLine.

```bash
$ dotnet build CommandLine.sln /p:Configuration=Debug|Release /p:Platform=x64|ARM64

For Windows x64
$ dotnet ./bin/<Configuration>/Windows/x64/<DotnetSDK>/VUISIS.Formula.x64.dll

For Linux x64
$ dotnet ./bin/<Configuration>/Linux/x64/<DotnetSDK>/VUISIS.Formula.x64.dll

For MacOS x64
$ dotnet ./bin/<Configuration>/MacOS/x64/<DotnetSDK>/VUISIS.Formula.x64.dll

For MacOS ARM64
$ dotnet ./bin/<Configuration>/MacOS/ARM64/<DotnetSDK>/VUISIS.Formula.ARM64.dll
```

To run unit tests with Formula, run the following command from
Src/Tests.

### Building Nuget Package & Installing Tool Locally
To build the formula nuget package, run from the folder Src/CommandLine dotnet pack. Run dotnet tool to install the program and add the folder containing the nupkg with --add-source.

```bash
$ dotnet pack /p:Configuration=Debug|Release /p:Platform=x64|ARM64
$ dotnet tool install --add-source ../../nupkg -g VUISIS.Formula.<x64|ARM64>
```

```bash
$ dotnet test Tests.csproj /p:Configuration=Debug|Release /p:Platform=x64|ARM64

For specific tests
$ dotnet test Tests.csproj /p:Configuration=Debug|Release /p:Platform=x64|ARM64 --filter "FullyQualifiedName=<NAMESPACE>.<CLASS>.<METHOD>"
```

You can exit the command line interpreter with the "exit" command.
