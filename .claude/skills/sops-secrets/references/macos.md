# SOPS, secrets, and device addition operations manual (macbook / macOS)

> **Build machine: macbook (Apple Silicon, nix-darwin)**

## Design premises

- Every file under `secrets/` is encrypted with `sops` before being committed
- The `inject` command handles encryption and placement in one go
- `devices/secrets.nix` scans the directory automatically and registers all secrets
- format is decided per category (new categories are judged automatically by extension)

---

## 1. Adding a secret (normal operation)

### Steps
```bash
# 1. create and edit the raw file in a temporary area
# macOS has no /dev/shm, so create a tmpfs RAM disk
RAMDISK=$(hdiutil attach -nomount ram://65536 | tr -d ' ')
newfs_hfs -v ramdisk "$RAMDISK" && mkdir -p /Volumes/ramdisk
mount -t hfs "$RAMDISK" /Volumes/ramdisk
hx /Volumes/ramdisk/filename.env

# 2. encrypt and place in dotfiles
python3 ~/.claude/skills/sops-secrets/scripts/inject.py /Volumes/ramdisk/filename.env <category-name>
# → secrets/<category-name>/filename.env.age is generated

# 3. release the RAM disk
umount /Volumes/ramdisk && hdiutil detach "$RAMDISK"

# 4. confirm generation
ls ~/dotfiles/secrets/<category-name>/

# 5. commit to dotfiles
cd ~/dotfiles && git add -A && git commit -m "..."
```

> **Simple alternative**: if the work finishes quickly, a temporary directory from `mktemp -d` is also acceptable.
> Note that the macOS default `/tmp` is disk-backed, so strictly it is not a RAM disk.

### Category and format mapping

| Category | format | Notes |
|---|---|---|
| In `legacyBinaryCategories` (`devices/secrets.nix`) | binary | Fixed binary regardless of extension |
| All other categories | Auto by extension | `.env`→dotenv, `.json`→json, others→binary |

> **Note (when placing a whole JSON/YAML file):**
> When you want to decrypt and place "the whole file" rather than a specific key of JSON or YAML, as with credentials.json, you need to keep it from being interpreted as `json` (key extraction) by auto-judgment.
> In that case, add the category to `legacyBinaryCategories` in `devices/secrets.nix`, then encrypt explicitly in binary format (`sops -e --input-type binary --output-type binary -i <file>`) and place it.

### When adding a new category

No change to `devices/secrets.nix` is needed. Just putting it into the new category with `inject` registers it automatically.

However, confirm that the new category is not included in `legacyBinaryCategories`:

```bash
grep "legacyBinaryCategories" ~/dotfiles/devices/secrets.nix
```

---

## 2. Decryption check
```bash
# dotenv format
sops --decrypt --input-type dotenv --output-type dotenv secrets/<category>/<file-name>.env.age

# binary format (categories in legacyBinaryCategories)
sops --decrypt --output-type binary secrets/<category>/<file-name>.age
```

---

## 3. Adding a new device

### Premise: know the failure pattern

When adding a new device, the cause of the build passing but user environment initialization breaking after boot is a **SOPS deadlock**.

```
New device's public key → not registered in .sops.yaml
→ secrets cannot be decrypted
→ Home Manager modules referencing secrets fail
→ GUI/shell settings break and you are dumped to TTY
```

Keep the order **key registration → re-encryption of existing secrets → build**.

### Steps

#### A. Initialize the disk

```bash
sudo wipefs -af /dev/nvme0n1
sudo partprobe /dev/nvme0n1
```

#### B. Build partitions manually (avoid TRIM)

Some SSDs can hang on TRIM requests, so use `--nodiscard`.

```bash
sudo mkfs.btrfs -f --nodiscard /dev/disk/by-partlabel/disk-main-root

sudo mount /dev/disk/by-partlabel/disk-main-root /mnt
sudo btrfs subvolume create /mnt/root
sudo btrfs subvolume create /mnt/home
sudo btrfs subvolume create /mnt/nix
sudo umount /mnt

sudo mount -t btrfs -o subvol=/root /dev/disk/by-partlabel/disk-main-root /mnt
sudo mkdir -p /mnt/{home,nix,boot}
sudo mount -t btrfs -o subvol=/home /dev/disk/by-partlabel/disk-main-root /mnt/home
sudo mount -t btrfs -o subvol=/nix,compress=zstd,noatime /dev/disk/by-partlabel/disk-main-root /mnt/nix
sudo mount /dev/disk/by-partlabel/disk-main-ESP /mnt/boot
```

#### C. Burn in the SOPS key first (important)

If this is not done before installing the OS, the user environment breaks.

```bash
sudo mkdir -p /mnt/var/lib/sops-nix
nix-shell -p ssh-to-age --run \
  "sudo cat /etc/ssh/ssh_host_ed25519_key | ssh-to-age -private-key" \
  | sudo tee /mnt/var/lib/sops-nix/key.txt > /dev/null
sudo chmod 600 /mnt/var/lib/sops-nix/key.txt
```

#### D. Install by remote build from macbook

```bash
# run from macbook
nix run github:nix-community/nixos-anywhere -- \
  --flake ".#<hostname>" \
  --phases install \
  root@<target_ip>
```

#### E. Add the new device's public key to the circle of trust

After the new device boots, get the age public key from the SSH host key:

```bash
# on the new device
nix-shell -p ssh-to-age --run \
  "cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-to-age"
```

Add the obtained public key to `.sops.yaml`:

```yaml
keys:
  - &newdevice age1xxxx...
creation_rules:
  - path_regex: secrets/.*$
    key_groups:
      - age:
          - *newdevice
          # keep all existing keys too
```

#### F. Re-encrypt all existing secrets (important)

Updating `.sops.yaml` alone does not include the new device's key in existing files.

```bash
cd ~/dotfiles
# binary format (those whose format can be inferred from the extension)
find secrets -name "*.age" ! -name "*.env.age" -exec sops updatekeys --yes {} \;
# dotenv format. With the `.age` extension sops misjudges it as JSON and fails with
# `Could not unmarshal input data`, so state input-type explicitly
find secrets -name "*.env.age" -exec sops updatekeys --yes --input-type dotenv {} \;
```

#### G. Commit dotfiles and apply to the new device

```bash
git add -A && git commit -m "add <hostname> to sops"
```

The new device can decrypt the secrets after `git pull` and a build (the user runs the build itself).

---

## 4. Troubleshooting

### Secret does not appear in `/run/secrets/`

```bash
# check that it is registered in the manifest
sudo cat $(sudo cat /run/current-system/activate | grep manifest | grep -o '/nix/store/[^ ]*') \
  | python3 -m json.tool | grep -A6 "problem-category"

# check that format is correct
grep "legacyBinaryCategories\|detectFormat" ~/dotfiles/devices/secrets.nix
```

### `cannot parse dotenv` error

Cause: trying to read a file encrypted in binary format as dotenv.

Fix: add the category to `legacyBinaryCategories`, or re-encrypt the file in dotenv format.

### `the key '<category>' cannot be found` error

Cause:
Occurs when, with the aim of decrypting a whole JSON file, it was registered by the automatic scan as in `secrets/<category>/filename.json.age`.
When a `format = "json"` secret name contains a slash (`/`), `sops-nix` automatically interprets it as a JSON key path and tries partial extraction, and errors because the key is not found.

Fix:
Add the category to `legacyBinaryCategories` in `devices/secrets.nix` so that the whole file is auto-judged and decrypted as binary (`format = "binary"`).
Also, when encrypting, encrypt explicitly in binary format with `sops -e --input-type binary --output-type binary -i <file-name>`.

### `unexpected end of JSON input`

Cause: the encrypted file is 0 bytes.

Fix: rerun `inject` to overwrite.

### `access to absolute path '/run' is forbidden`

Cause: an absolute path was referenced during pure evaluation.

Fix: use `config.lib.file.mkOutOfStoreSymlink` to defer evaluation.

---

## 5. Referencing secrets in Home Manager

```nix
home.file.".ssh/id_ed25519".source =
  config.lib.file.mkOutOfStoreSymlink
    osConfig.sops.secrets."common/id_ed25519.txt".path;
```

Do not write `/run/secrets/...` directly as a string. Always use `config.sops.secrets.KEY.path`.
