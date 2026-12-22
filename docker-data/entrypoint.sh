#!/usr/bin/bash
set -e

USERNAME="${DKR_USER_NAME:?DKR_USER_NAME is not set}"

# Use the container's existing IDs if none are supplied.
HOST_UID="${HOST_UID:-$(id -u "$USERNAME")}"
HOST_GID="${HOST_GID:-$(id -g "$USERNAME")}"

# Validate the IDs.
if ! [[ "$HOST_UID" =~ ^[0-9]+$ &&
        "$HOST_GID" =~ ^[0-9]+$ ]]; then
    echo "Error: HOST_UID and HOST_GID must be numeric." >&2
    exit 1
fi

if (( 10#$HOST_UID == 0 || 10#$HOST_GID == 0 )); then
    echo "Error: Root UID/GID is not permitted." >&2
    exit 1
fi

if [[ "$(id -u)" != "0" ]]; then
    exec "$@"
fi

# Update the group ID if necessary.
CURRENT_GID="$(id -g "$USERNAME")"

if [[ "$CURRENT_GID" != "$HOST_GID" ]]; then
    groupmod -g "$HOST_GID" "$USERNAME"
fi

# Update the user ID if necessary.
CURRENT_UID="$(id -u "$USERNAME")"

if [[ "$CURRENT_UID" != "$HOST_UID" ]]; then
    usermod -u "$HOST_UID" "$USERNAME"
fi

# Update ownership of the user's home directory.
USER_HOME="$(getent passwd "$USERNAME" | cut -d: -f6)"

if [[ -n "$USER_HOME" && -d "$USER_HOME" ]]; then
    chown -R "$HOST_UID:$HOST_GID" "$USER_HOME"
fi

# Execute the requested command as the non-root user.
exec gosu "$USERNAME" "$@"
