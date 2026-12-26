{ pkgs, lib, ... }:
let
  ctx = pkgs.rustPlatform.buildRustPackage rec {
    pname = "ctx";
    version = "0.24.0";
    src = pkgs.fetchFromGitHub {
      owner = "ctxrs";
      repo = "ctx";
      rev = "v${version}";
      hash = "sha256-ctlDglcgUA34qxsOGxLktUS6cLUK0wMcnb3HrHjyz3Y=";
    };
    cargoHash = "sha256-868tSR3GjN/WvYHG738iBW0VwxnhndUxZ7fSo7OsFzo=";
    # The workspace has several crates besides ctx-cli, but only the `ctx` binary itself
    # (crates/ctx-cli) is wanted in home.packages
    cargoBuildFlags = [ "-p" "ctx" ];

    # ctx-cli's fastembed enables ort-download-binaries-*, and ort-sys's
    # build script downloads the ONNX Runtime prebuilt during the build. NixOS has
    # sandbox = true, so name resolution fails and the build dies (Nix on macOS has the sandbox
    # disabled by default, so it happened to pass).
    # With ORT_LIB_LOCATION set, the build script skips the download branch and links
    # against the library there. The default is static linking, though, and nixpkgs' onnxruntime
    # only has a shared library, so ORT_PREFER_DYNAMIC_LINK=1 is also needed (without it the build
    # fails with "could not link to the ONNX Runtime build in ...").
    # The value is passed straight to `-L native=`, so point directly at the lib directory.
    # No feature changes, so Cargo.lock, vendor and cargoHash are unchanged.
    # (switching to ort-load-dynamic fails offline resolution because libloading is not in vendor)
    ORT_LIB_LOCATION = "${pkgs.onnxruntime}/lib";
    ORT_PREFER_DYNAMIC_LINK = "1";

    # rusqlite's bundled feature builds sqlite from C source, so cc is needed
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.onnxruntime ];

    doCheck = false;
  };
in
{
  home.packages = [ ctx ];

  # The daemon is off by default in the prerelease, and `ctx daemon enable` enables it by writing to each machine's config.toml.
  # Kept outside Nix it would be lost when moving machines, so declare it here. When enabled, the daemon
  # also starts along with import and keeps the default sources (~/.claude/projects etc.) up to date.
  # It is a read-only symlink, so `ctx daemon disable` fails. To stop it, edit this.
  home.file.".ctx/config.toml" = {
    force = true;
    text = ''
      [daemon]
      enabled = true
    '';
  };
}
