#!/usr/bin/env bash
#
# This script is a part of nbw.oci.triere Ansible role
#

set -o nounset
set -o errtrace
set -o pipefail

# CONSTANTS BEGIN
readonly PATH=/bin:/usr/bin:/sbin:/usr/sbin

typeset bn=""
bn="$(basename "$0")"
readonly bn

readonly BIN_REQUIRED="jq"
# CONSTANTS END

main() {
    local fn=${FUNCNAME[0]}

    trap 'except $LINENO' ERR

    checks

    if ! command -v nft >/dev/null
    then
	log_info "no nft command is present, exiting"
	exit 0
    fi

    (
	flock -x -w 9 9

	local handle=""

	handle=$(nft -j list chain inet netavark FORWARD | jq -rM '[.nftables[] | select(.rule?) | select(.rule.expr[]? | tostring | contains("invalid"))] | .[0].rule.handle')

	if [[ $handle == 'null' ]]
	then
	    log_info "nft netavark rule already fixed (probably)"
	elif [[ $handle =~ ^[0-9]+$ ]]
	then
	    # shellcheck disable=SC2086
	    nft delete rule inet netavark FORWARD handle $handle
	    log_info "nft netavark rule fix applied"
	else
	    log_err "unhandled error, \$handle is [$handle]"
	fi

    ) 9>/run/lock/nft_netavark_fix.lock

    exit 0
}

checks() {
    local fn=${FUNCNAME[0]}
    # Required binaries check
    for i in $BIN_REQUIRED; do
        if ! command -v "$i" >/dev/null
        then
            log_err "Required binary '$i' is not installed"
            false
        fi
    done
}
# shellcheck disable=SC2329
except() {
    local ret=$?
    local no=${1:-no_line}

    log_crit "Error occured in function '$fn' near line ${no}."
# shellcheck disable=SC2086
    exit $ret
}

log_info() {
    echo "$bn | INFO | $*"
}

log_err() {
    echo "$bn | ERR | $*" >&2
}
# shellcheck disable=SC2329
log_crit() {
    echo "$bn | CRIT | $*" >&2
}

main

## EOF ##
