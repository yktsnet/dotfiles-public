# Absorbs OS differences. Call only from inside functions (do not depend on the initContent concatenation order).
# What really differs between NixOS and macOS is only the BSD/GNU sed -i syntax, how to open with the
# default app, and functions that drive Linux hardware / systemd directly. Those differences are contained here,
# and the other files in functions/ are read identically by both OSes.
_is_darwin() {
  [[ "$OSTYPE" == darwin* ]]
}

# sed -i: GNU takes no argument, BSD needs an empty backup suffix
_sed_i() {
  if _is_darwin; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}

# Open a URL or file with the default app
_open() {
  if _is_darwin; then
    open "$@"
  else
    xdg-open "$@"
  fi
}

# Use at the top of functions that drive Linux hardware, systemd or NetworkManager directly.
# On darwin, instead of breaking silently, say what it depends on and return. The argument is that dependency
_linux_only() {
  if _is_darwin; then
    print -u2 "${funcstack[2]}: Linux only ($1)"
    return 1
  fi
}
