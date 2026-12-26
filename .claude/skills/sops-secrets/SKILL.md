---
name: sops-secrets
description: Operating procedure for encrypting, decrypting, adding, and re-encrypting secrets with sops / age (secret の暗号化). Always use when encrypting or injecting a secret, touching anything under `secrets/`, changing `.sops.yaml` or `devices/secrets.nix`, registering a new device's key, and when dealing with sops-related errors (cannot parse dotenv / unexpected end of JSON input, etc.).
allowed-tools: Bash(python3 ~/.claude/skills/sops-secrets/scripts/inject.py *)
paths:
  - "secrets/**"
  - "**/.sops.yaml"
  - "**/secrets.nix"
---

# sops-secrets

Secret operation for the fleet. Everything under `secrets/` is committed encrypted with sops (age keys), and the `inject` command handles encryption and placement in one go. `devices/secrets.nix` scans the directory automatically and registers all secrets.

**Note when the Agent runs it**: Claude Code's Bash tool runs in a shell that does not load zsh functions, so the Agent must always call the substance `python3 ~/.claude/skills/sops-secrets/scripts/inject.py <file> <category>` directly (the command examples below are all in this form).

## Safety rules

- Do not put plaintext secrets in the repo or in disk-backed areas. Create raw files only on a RAM disk
- Reading, editing, and creating under `secrets/` are denied in settings.json. There are no exceptions by format (the `Read` / `Edit` denies apply to the whole path, and the `Edit` deny covers all editing tools including Write). The only thing the Agent can do is new writes via `inject`
  - When the decrypted value itself (output of `sops --decrypt`) needs to be checked, either feed it directly to a command without displaying the value, or ask the user (this rule does not change regardless of format)
- Do not write real values in explanatory text of Issues / PRs / commits. Read the dictionary in `secrets-agents/` and use `<PLACEHOLDER>` (the secret masking rule of the global CLAUDE.md)

## Adding a secret (normal operation)

```bash
# 1. create and edit the raw file on a RAM disk
#    Linux:
hx /dev/shm/filename.env
#    macOS (there is no /dev/shm, so create a RAM disk; details in references/macos.md):
RAMDISK=$(hdiutil attach -nomount ram://65536 | tr -d ' ')
newfs_hfs -v ramdisk "$RAMDISK" && mkdir -p /Volumes/ramdisk
mount -t hfs "$RAMDISK" /Volumes/ramdisk
hx /Volumes/ramdisk/filename.env

# 2. encrypt and place in dotfiles (the .age extension is added automatically; format is decided by extension: .env → dotenv, .json → json, others → binary)
# the Agent calls the substance directly (see "Note when the Agent runs it" above)
python3 ~/.claude/skills/sops-secrets/scripts/inject.py <raw file path> <category name>
# → secrets/<category name>/filename.env.age is generated

# 3. confirm generation (the .age exists. on macOS release the RAM disk:
#    umount /Volumes/ramdisk && hdiutil detach "$RAMDISK")
ls ~/dotfiles/secrets/<category name>/

# 4. commit
cd ~/dotfiles && git add -A && git commit -m "..."
# 5. on each device, pull → rebuild decrypts the new secret
#    (the user runs nixos-rebuild / darwin-rebuild / home-manager switch. The Agent does not)
```

## Rotating a secret or syncing it with another system (GitHub webhook secret, etc.)

**The Agent must not try to read an existing secret with `sops --decrypt`.** Decrypting `secrets/` is not permitted to the Agent for JSON/binary/dotenv alike (only new writes via `inject` are permitted), and the classifier always blocks it. You get stuck the moment the value is needed, so **proceed from the start in an order that absolutely never needs decryption**.

**This order is not "just in case" but mandatory**: when `inject.py` succeeds in encrypting, it deletes the original plaintext file itself with `src.unlink()` (`scripts/inject.py`). That is, once `inject` is run first, the plaintext used that time disappears completely from the Agent's hands, and the only means to get it back later (`sops --decrypt`) is not permitted to the Agent. So distribution to sync destinations must always finish before inject.

1. Generate the new value on a RAM disk (do not go read the existing value. Recreate the value itself)
2. **While the plaintext is still in your hands**, apply it to all sync destinations (e.g. update the GitHub webhook secret with `gh api -X PATCH .../hooks/{id} -f config[secret]=@<file on RAM disk>`). Do not embed the value directly in the command string as in `-f config[secret]=<value>`; reference a file with `@<file path>` (if the value is exposed as a Bash command argument, that in itself may be blocked separately by the classifier)
3. After all sync destinations are updated, finally encrypt and place in dotfiles with `python3 ~/.claude/skills/sops-secrets/scripts/inject.py <file on RAM disk> <category name>` (on success the original file is deleted automatically. No manual deletion needed)
4. If `inject` fails for some reason, the file on the RAM disk still remains, so you can rerun. Do not try to recover from failure with `sops --decrypt`

If you fail partway and want to rely on `sops --decrypt`, stop there and ask the user to hand over the value (do not try to work around it).

## Categories and format

| Category | format |
|---|---|
| Categories listed in `legacyBinaryCategories` (`devices/secrets.nix`) | Fixed binary (does not use automatic judgment by extension) |
| All other categories | Judged automatically by extension: `.env`→dotenv, `.json`→json, others→binary |

- A new category needs no change to `devices/secrets.nix`. Just putting it in with `inject` registers it automatically
- To place a JSON/YAML as "the whole file", avoid json auto-judgment (key extraction). Add the category to `legacyBinaryCategories` and encrypt with `sops -e --input-type binary --output-type binary -i <file>`

## 復号確認

```bash
# dotenv format
sops --decrypt --input-type dotenv --output-type dotenv secrets/<category>/<file name>.env.age

# binary format (categories in legacyBinaryCategories)
sops --decrypt --output-type binary secrets/<category>/<file name>.age
```

## Adding a new device and troubleshooting

Getting the order wrong leads to a SOPS deadlock (key unregistered → decryption fails → Home Manager breaks → dumped to TTY). Strictly keep the order **key registration → re-encryption of existing secrets → build**. Re-encryption is split into two runs by format (dotenv is misjudged as JSON from the `.age` extension, so `--input-type dotenv` is needed. Doing it in one `find` makes only the dotenv part fail silently, and that one file causes `sops-install-secrets` to abort entirely).

For detailed procedures and handling by error, choose by the OS of the working machine:

- Linux (from linux-desktop, etc.): [references/linux.md](references/linux.md)
- macOS (from macbook): [references/macos.md](references/macos.md)

When referencing a secret from Home Manager, do not write `/run/secrets/...` directly as a string; use `config.lib.file.mkOutOfStoreSymlink` + `osConfig.sops.secrets."<KEY>".path`.
