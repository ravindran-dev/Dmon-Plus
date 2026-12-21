# Load in an interactive Bash session until the Dmon CLI contains the native subcommand.
# SPDX-License-Identifier: MIT
dmon() {
    if [[ ${1-} == plus ]]; then
        shift
        command dmon-plus-cli "$@"
    else
        command dmon "$@"
    fi
}
