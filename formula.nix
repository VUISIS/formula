{ lib, stdenv, buildDotnetModule, dotnetCorePackages, fetchurl }:

let
  # Z3 releases after 4.12.2 are not published on nuget.org; use the official
  # package attached to the Z3 GitHub release (same file as Bld/fetch-z3.sh).
  z3Version = "5.5.0";
  z3Url = "https://github.com/Z3Prover/z3/releases/download/z3-${z3Version}/Microsoft.Z3.${z3Version}.nupkg";
  z3Hash = "sha256-NjrcJgMKzI59fqUL7/UpqjFhDdGetBFmRt3jleElVhk=";

  # Offline NuGet package for the build itself.
  z3Package = dotnetCorePackages.fetchNupkg {
    pname = "Microsoft.Z3";
    version = z3Version;
    url = z3Url;
    hash = z3Hash;
  };

  # Raw .nupkg for the local feed (Ext/Z3/nuget, see nuget.config) used by fetch-deps.
  z3Nupkg = fetchurl {
    name = "Microsoft.Z3.${z3Version}.nupkg";
    url = z3Url;
    hash = z3Hash;
  };

  platform = if stdenv.hostPlatform.isAarch64 then "ARM64" else "x64";
  assemblyName = "VUISIS.Formula.${platform}";
in
buildDotnetModule {
  pname = "formula-dotnet";
  version = "2.0";
  buildType = "Release";

  src = ./.;

  # Regenerate with: nix build .#default.fetch-deps && ./result deps.json
  nugetDeps = ./deps.json;
  projectFile = "Src/CommandLine/CommandLine.csproj";

  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;

  dotnetFlags = [
    "-p:TargetFramework=net10.0"
    "-p:TargetFrameworks=net10.0"
    "-p:Platform=${platform}"
  ];

  buildInputs = [ z3Package ];

  # libz3 from the NuGet package links against libstdc++.
  runtimeDeps = [ stdenv.cc.cc.lib ];

  postPatch = ''
    mkdir -p Ext/Z3/nuget
    cp ${z3Nupkg} Ext/Z3/nuget/Microsoft.Z3.${z3Version}.nupkg
  '';

  executables = [ assemblyName ];

  postFixup = ''
    mv $out/bin/${assemblyName} $out/bin/formula
  '';

  meta = with lib; {
    description = "Formal Specifications for Verification and Synthesis";
    homepage = "https://github.com/VUISIS/formula-dotnet";
    license = licenses.mspl;
    maintainers = with maintainers; [ siraben ];
    platforms = platforms.unix;
    mainProgram = "formula";
  };
}
