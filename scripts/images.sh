#!/usr/bin/env bash
# Sourced by host entry points. Resolve local tags once, then use immutable IDs.
image_info() {
    docker image inspect "$1" --format '{{.Id}} {{.Os}}/{{.Architecture}} {{index .Config.Labels "org.gem5.rocjitsu.revision"}}'
}

resolve_sdk() {
    local info
    info=$(image_info "${SDK_IMAGE:-ghcr.io/ripopov/gem5-gpu-hsakmt-sdk:latest}")
    read -r sdk platform revision <<< "$info"
}

resolve_runner() {
    local info runner_platform runner_revision
    info=$(image_info "${RUNNER_IMAGE:-ghcr.io/ripopov/gem5-gpu-hsakmt-sdk:latest}")
    read -r runner runner_platform runner_revision <<< "$info"
    if [[ "$platform" != "$runner_platform" || -z "$revision" || "$revision" == '<no value>' || "$revision" != "$runner_revision" ]]; then
        echo 'SDK and runner must have matching platforms and nonempty rocjitsu revisions.' >&2
        return 1
    fi
}
