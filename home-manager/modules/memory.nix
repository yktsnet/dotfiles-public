{ config, lib, ... }:
{
  # Keep the source of truth for persistent memory under dotfiles and make ~/memory a symlink to it (so sync and conflict resolution across devices go through git; hooks keep referring to $HOME/memory and need no change). An activation script rather than home.file, to avoid the whole activation failing on a collision with an existing real directory or link (same reason as claude.nix).
  home.activation.memorySymlink = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    src="${config.home.homeDirectory}/dotfiles/memory"
    dst="${config.home.homeDirectory}/memory"

    if [ ! -d "$src" ]; then
      echo "memory.nix: $src does not exist. Create memory/ or remove this module from imports." >&2
    elif [ -L "$dst" ]; then
      ln -sfn "$src" "$dst"
    elif [ -e "$dst" ]; then
      echo "memory.nix: $dst exists as a real directory or file. Move and merge its contents into $src, then delete it." >&2
    else
      ln -s "$src" "$dst"
    fi
  '';
}
