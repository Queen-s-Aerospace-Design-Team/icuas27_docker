#!/bin/bash
set -e

USERNAME="${USERNAME:-qadt}"
WORKSPACE="${QADT_WORKSPACE:-/home/${USERNAME}/ws}"

if [ "$(id -u)" = "0" ]; then
    if [ -d "${WORKSPACE}" ]; then
        HOST_UID="$(stat -c %u "${WORKSPACE}")"
        HOST_GID="$(stat -c %g "${WORKSPACE}")"

        # Mac shows mounted files as root (0) and handles ownership itself.
        if [ "${HOST_UID}" != "0" ] && [ "${HOST_GID}" != "0" ] \
            && [ "${HOST_UID}" != "$(id -u "${USERNAME}")" ]; then
            echo "[entrypoint] Matching ${USERNAME} to your UID ${HOST_UID} / GID ${HOST_GID}"
            groupmod --non-unique --gid "${HOST_GID}" "${USERNAME}"
            usermod --non-unique --uid "${HOST_UID}" --gid "${HOST_GID}" "${USERNAME}"
        fi
    fi

    exec gosu "${USERNAME}" "$0" "$@"
fi

source "${LUS_DIR:-/opt/lus}/setup.bash"
exec "$@"