# Installing a tool that isn't in nixpkgs, with Nix

The standard approach for "I want a handy tool right now, but running `npx` / `pip install` directly is inconsistent when everything else is Nix-managed."
Principle: **if nixpkgs has it, use that. If not, write a derivation and add it to `home.packages`.** Don't use bare `npx` routinely or install global npm/pip packages (it breaks reproducibility).

First, check availability:

```sh
nix eval nixpkgs#<pkg> --raw 2>&1 | head   # if present, use it
npm view <pkg> version bin                  # check whether it is an npm package, and its bin name
```

---

## Python tools: `buildPythonApplication`

`fetchFromGitHub` + pinned hash + `buildPythonApplication`.

```nix
pkgs.python3Packages.buildPythonApplication rec {
  pname = "...";
  version = "x.y.z";
  pyproject = true;
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";   # at first use lib.fakeHash, then fill in the real value from the error
  };
  build-system = with pkgs.python3Packages; [ hatchling ];
  dependencies = with pkgs.python3Packages; [ httpx click ];
  doCheck = false;
}
```

If external assets such as a browser are needed at runtime, wrap with `symlinkJoin` + `makeWrapper`.

## Rust tools: `buildRustPackage`

A build script that accesses the network during the build (such as `ort-sys` fetching the prebuilt ONNX Runtime) fails at name resolution in the NixOS sandbox. It passes on macOS because Nix turns the sandbox off there by default. If an environment variable disables the download, set it and point to the library in nixpkgs. When the workspace has several crates, build only the binary you need with `cargoBuildFlags = [ "-p" "<crate>" ]`.

```nix
pkgs.rustPlatform.buildRustPackage rec {
  pname = "...";
  version = "x.y.z";
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";
  };
  cargoHash = "sha256-...";   # at first use lib.fakeHash, then fill in the real value from the error
  doCheck = false;
}
```

---

## npm / node tools: `buildNpmPackage`

The Node counterpart of the Python approach. Needs `package-lock.json`.

```nix
pkgs.buildNpmPackage rec {
  pname = "...";
  version = "x.y.z";
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";
  };
  npmDepsHash = "sha256-...";   # FOD. Use lib.fakeHash at first, then fill in the real value from the build error
  dontNpmBuild = false;         # whether a build is needed depends on the package
}
```

`npmDepsHash` is a fixed output computed from `package-lock.json` in src. A tag without a lock file fails; use the fallback below.

---

## Fallback: wrap npx with `writeShellScriptBin`

Use this when there is no lockfile or writing a derivation is too much work. It is less pure, but the version stays pinned and managed by Nix.

```nix
pkgs.writeShellScriptBin "<name>" ''
  exec ${pkgs.nodejs}/bin/npx --yes <pkg>@x.y.z "$@"
''
```

---

## Wiring (where to put it)

- For a standalone tool, create `home-manager/modules/<name>.nix` and, inside it, the derivation definition + `home.packages = [ pkg ];`.
- Import it into the devices that need it. There are two routes:
  - Common to Linux: `imports` in `devices/common/home.nix`.
  - Per device: `imports` in `devices/<host>/home.nix`, or written directly in `home.packages`.
- Decide which hosts use it before wiring (don't add it to every host).

## Following updates

Dependabot's `nix` ecosystem does not cover this technique (writing `fetchFromGitHub` directly in the derivation). Dependabot only looks at `flake.lock` (flake inputs), so a version/rev/hash pinned by hand outside the flake is not updated automatically; you update it yourself.
If there get to be more of these, you could move them into flake inputs (`flake = false;`), but dependency hashes such as `cargoHash`/`npmDepsHash` do not update with them, so that automates only part of it. For a single one, updating by hand is enough.

## Static checks

`nix-instantiate --parse <file>` (syntax). Leave the actual build check (`home-manager build` / `nix flake check`) to the user.
Resolving hashes needs a real build, so hand it over with the first-time `lib.fakeHash` replacement written into the verification steps.
