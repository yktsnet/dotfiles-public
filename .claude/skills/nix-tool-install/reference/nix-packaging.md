# Installing a tool not in nixpkgs under Nix management

"I suddenly want to add a handy tool. But running `npx` / `pip install` directly is inconsistent when everything else is Nix-managed" — the standard approach for that.
Principle: **use nixpkgs if it has it. If not, write a derivation and add it to `home.packages`.** Avoid routine bare `npx` and global npm/pip (reproducibility breaks).

First, check availability:

```sh
nix eval nixpkgs#<pkg> --raw 2>&1 | head   # if present, adopt immediately
npm view <pkg> version bin                  # check whether it is npm-made and the bin name
```

---

## Python tools — `buildPythonApplication`

`fetchFromGitHub` + pinned hash + `buildPythonApplication`.

```nix
pkgs.python3Packages.buildPythonApplication rec {
  pname = "...";
  version = "x.y.z";
  pyproject = true;
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";   # first time use lib.fakeHash → fill in the real value shown in the error
  };
  build-system = with pkgs.python3Packages; [ hatchling ];
  dependencies = with pkgs.python3Packages; [ httpx click ];
  doCheck = false;
}
```

If external assets such as a browser are needed at runtime, wrap with `symlinkJoin` + `makeWrapper`.

## Rust tools — `buildRustPackage`

A build script that goes to the network during the build (such as `ort-sys` fetching the ONNX Runtime prebuilt) fails name resolution in the NixOS sandbox. It passes on macOS because Nix has the sandbox off there by default. If an environment variable stops the download, point it at the library in nixpkgs. When the workspace has several crates, build only the binary you need with `cargoBuildFlags = [ "-p" "<crate>" ]`.

```nix
pkgs.rustPlatform.buildRustPackage rec {
  pname = "...";
  version = "x.y.z";
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";
  };
  cargoHash = "sha256-...";   # first time use lib.fakeHash → fill in the real value shown in the error
  doCheck = false;
}
```

---

## npm / node tools — `buildNpmPackage`

The node version of the Python one. Needs `package-lock.json`.

```nix
pkgs.buildNpmPackage rec {
  pname = "...";
  version = "x.y.z";
  src = pkgs.fetchFromGitHub {
    owner = "..."; repo = "..."; rev = "vx.y.z";
    hash = "sha256-...";
  };
  npmDepsHash = "sha256-...";   # FOD. first time lib.fakeHash → fill in the real value from the build error
  dontNpmBuild = false;         # whether a build is needed depends on the package
}
```

`npmDepsHash` is a fixed output computed from `package-lock.json` in src. A tag without a lock file will not pass → go to the fallback below.

---

## Fallback — wrap npx with `writeShellScriptBin`

When there is no lockfile or turning it into a derivation is too heavy. Purity drops, but version-pinned Nix management is kept.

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
- Decide which hosts use it before wiring (do not scatter it to all hosts).

## Following updates

This technique (writing `fetchFromGitHub` directly in the derivation) is outside dependabot's `nix` ecosystem. dependabot only looks at `flake.lock` (flake inputs); a version/rev/hash pinned by hand outside flake is not updated automatically, and following it needs manual work.
When candidates increase, there is also the option of cutting them out into flake inputs (`flake = false;`), but dependency hashes such as `cargoHash`/`npmDepsHash` do not move with it, so it is only partial automation. For a single item, manual work is enough.

## Static checks

`nix-instantiate --parse <file>` (syntax). Leave confirmation by actual build (`home-manager build` / `nix flake check`) to the user.
Resolving hashes needs a real build, so state the first-time `lib.fakeHash` refill in the verification steps and hand it over.
