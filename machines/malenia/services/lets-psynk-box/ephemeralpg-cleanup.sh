# Older sessions still use /tmp. pg_tmp creates a versioned data directory.
shopt -s nullglob
for cluster in /tmp/ephemeralpg.* "${SYSTMP:?}"/ephemeralpg.*; do
  [[ -d "$cluster" && ! -L "$cluster" && -O "$cluster" ]] || continue

  # pg_tmp claims a spare by unlinking NEW. Remember it before the scan so
  # that only one of us can claim an old spare.
  spare=false
  if [[ -e "$cluster/NEW" ]]; then spare=true; fi

  recent=$(find "$cluster" -xdev -mmin -240 -printf x -quit) || continue
  [[ -z "$recent" ]] || continue

  for pidfile in "$cluster/postmaster.pid" "$cluster"/*/postmaster.pid; do
    [[ ! -L "$pidfile" ]] || continue 2
    [[ -e "$pidfile" ]] || continue
    [[ -f "$pidfile" ]] || continue 2
    pid=
    IFS= read -r pid < "$pidfile" || true
    # PostgreSQL writes a negative PID in single-user mode.
    pid=${pid#-}
    if [[ "$pid" =~ ^[1-9][0-9]*$ && -d "/proc/$pid" ]]; then
      continue 2
    fi
  done

  if "$spare"; then
    rm -- "$cluster/NEW" || continue
  fi
  rm -r --one-file-system -- "$cluster" || exit 1
  printf 'Removed %s\n' "$cluster"
done
