#!/bin/bash

# Copyright 2026 Gianluca Sartori
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# ============================================================
# OMG Start Script
# ============================================================
set -u

# ------------------------------------------------------------
# Configuration
# ------------------------------------------------------------
BOOT_DIR="/boot"

# OMG scripts
OMG_DIR="${BOOT_DIR}/omg"
INSTALL_COLLECTION="${OMG_DIR}/bin/install-collection.sh"

# OMG data
OMG_ROMS_DIR="/roms/omg"

# Installation state
INSTALLED_FLAG="${OMG_ROMS_DIR}/omg-installed"
BOOT_COUNT_FILE="${OMG_ROMS_DIR}/omg-boot-count"

# Random rotation state
RANDOM_INDEX_FILE="${OMG_ROMS_DIR}/omg-random-index"

# Logs
LOG_DIR="${OMG_DIR}/logs"
LOG_FILE="${LOG_DIR}/omg.log"

# RetroArch configuration
CONFIG_DIR="${OMG_ROMS_DIR}/config"
RETROARCH_CONFIG="${CONFIG_DIR}/retroarch.cfg"

# ROM root
ROM_ROOT="${OMG_ROMS_DIR}/roms"
BIOS_DIR="${ROM_ROOT}/bios"

# ------------------------------------------------------------
# RetroArch
# ------------------------------------------------------------
RETROARCH="/usr/local/bin/retroarch"

# ------------------------------------------------------------
# RetroArch cores
# ------------------------------------------------------------
CORE_DIR="/home/ark/.config/retroarch/cores"
CORE=""

# ------------------------------------------------------------
# Read configuration
# ------------------------------------------------------------
source "${OMG_DIR}/bin/config.sh"
load_omg_config || exit 1

# ------------------------------------------------------------
# Sort ROMs using the configured selection order
# ------------------------------------------------------------
sort_roms()
{
    if [ "${OMG_CONFIG_VALUES[rom_selection_sort_ascending]:-true}" = "false" ]; then
        sort -fr
    else
        sort -f
    fi
}

# ------------------------------------------------------------
# Init logging
# ------------------------------------------------------------
source "${OMG_DIR}/bin/logging.sh"
init_logging "START"

# ------------------------------------------------------------
# Timing
# ------------------------------------------------------------
START_TIME=$(date +%s%3N)

# ------------------------------------------------------------
# Select core from ROM directory
# ------------------------------------------------------------
select_core()
{
    local ROM_PATH
    local CORE_NAME

    CORE=""
    case "$ROM" in
        "$ROM_ROOT"/*/*)
            ROM_PATH="${ROM#"$ROM_ROOT"/}"
            CORE_NAME="${ROM_PATH%%/*}"
            ;;
        *)
            error "Unable to determine core."
            error "ROM=$ROM"
            return 1
            ;;
    esac

    case "$CORE_NAME" in
        ""|.*)
            error "Invalid core directory: $CORE_NAME"
            return 1
            ;;
        mame2003)
            # Compatibility with collections using the old folder name.
            CORE_NAME="mame2003_plus"
            ;;
    esac

    # Core library filenames use underscores, even if the ROM folder has spaces.
    CORE_NAME="${CORE_NAME// /_}"

    CORE="${CORE_DIR}/${CORE_NAME}_libretro.so"
    log "ROM core directory: ${ROM_PATH%%/*}"
    log "Using core: $CORE"

    return 0
}

# ------------------------------------------------------------
# Check if file is a valid ROM
# ------------------------------------------------------------
is_valid_rom()
{
    local FILE="$1"
    local BASENAME
    local LOWERCASE_BASENAME

    BASENAME=$(basename "$FILE")
    LOWERCASE_BASENAME="${BASENAME,,}"

    # Neo Geo BIOS archives must not be selected as games.
    if [ "$LOWERCASE_BASENAME" = "neogeo.zip" ]; then
        return 1
    fi

    # Accept ZIP archives and common PlayStation disc/image formats.
    # For BIN/CUE games, select the CUE sheet so track layout is preserved.
    case "$LOWERCASE_BASENAME" in
        *.zip|*.cue|*.chd|*.pbp|*.iso|*.m3u|*.ccd)
            ;;
        *)
            return 1
            ;;
    esac

    # Reject hidden files and macOS AppleDouble files.
    case "$BASENAME" in
        .*|._*)
            return 1
            ;;
    esac

    return 0
}

# ------------------------------------------------------------
# Find first ROM in the configured alphabetical order
# ------------------------------------------------------------
find_first_rom()
{
    local FILE

    while IFS= read -r FILE; do

        if is_valid_rom "$FILE"; then
            echo "$FILE"
            return 0
        fi

    done < <(
        find "$ROM_ROOT" \
            -path "$BIOS_DIR" -prune -o \
            -mindepth 2 -maxdepth 2 \
            -not -path "$ROM_ROOT/.*/*" \
            -type f \
            -print 2>/dev/null |
        sort_roms
    )

    return 1
}

# ------------------------------------------------------------
# Build global random ROM list
# ------------------------------------------------------------
build_random_list()
{
    local DIR
    local FILE

    for DIR in "$ROM_ROOT"/*/random
    do

        log "Scanning random directory:"
        log "$DIR"

        if [ ! -d "$DIR" ]; then
            log "Random directory does not exist:"
            log "$DIR"
            continue
        fi

        while IFS= read -r FILE; do

            if is_valid_rom "$FILE"; then
                log "Found random ROM:"
                log "$FILE"

                echo "$FILE"
            fi

        done < <(
            find "$DIR" \
                -maxdepth 1 \
                -type f \
                -print 2>/dev/null |
            sort_roms
        )

    done
}

# ------------------------------------------------------------
# Select next random-rotation ROM
# ------------------------------------------------------------
select_random_rotation_rom()
{
    local RANDOM_LIST
    local RANDOM_COUNT
    local RANDOM_INDEX
    local SELECTED_ROM

    RANDOM_LIST=$(build_random_list)

    if [ -z "$RANDOM_LIST" ]; then
        log "No ROMs found in random directories."
        return 1
    fi

    RANDOM_COUNT=$(printf '%s\n' "$RANDOM_LIST" | wc -l)

    if [ -f "$RANDOM_INDEX_FILE" ]; then
        RANDOM_INDEX=$(cat "$RANDOM_INDEX_FILE" 2>/dev/null)
    else
        RANDOM_INDEX=0
    fi

    if ! [[ "$RANDOM_INDEX" =~ ^[0-9]+$ ]]; then
        RANDOM_INDEX=0
    fi

    RANDOM_INDEX=$((RANDOM_INDEX % RANDOM_COUNT))

    SELECTED_ROM=$(
        printf '%s\n' "$RANDOM_LIST" |
        sed -n "$((RANDOM_INDEX + 1))p"
    )

    if [ -z "$SELECTED_ROM" ]; then
        error "Unable to select ROM from random rotation."
        return 1
    fi

    # Save next index.
    NEXT_INDEX=$((RANDOM_INDEX + 1))

    if [ "$NEXT_INDEX" -ge "$RANDOM_COUNT" ]; then
        NEXT_INDEX=0
    fi

    if ! echo "$NEXT_INDEX" > "$RANDOM_INDEX_FILE"; then
        error "Unable to update random rotation index:"
        error "$RANDOM_INDEX_FILE"
        return 1
    fi

    # Force filesystem buffers to disk.
    sync

    ROM="$SELECTED_ROM"

    log "Global random rotation:"
    log "Random ROM count: $RANDOM_COUNT"
    log "Current random index: $RANDOM_INDEX"
    log "Next random index: $NEXT_INDEX"
    log "Selected random ROM:"
    log "$ROM"

    return 0
}

# ------------------------------------------------------------
# Start
# ------------------------------------------------------------
log ""
log "============================================================"
log "OMG STARTED"
log "============================================================"

log "PID: $$"
log "User: $(id -un)"
log "UID: $(id -u)"
log "Start timestamp: $(timestamp)"

log "OMG_DIR=$OMG_DIR"
log "OMG_ROMS_DIR=$OMG_ROMS_DIR"
log "INSTALL_COLLECTION=$INSTALL_COLLECTION"
log "INSTALLED_FLAG=$INSTALLED_FLAG"
log "BOOT_COUNT_FILE=$BOOT_COUNT_FILE"
log "RANDOM_INDEX_FILE=$RANDOM_INDEX_FILE"

log "LOG_DIR=$LOG_DIR"
log "CONFIG_DIR=$CONFIG_DIR"

log "ROM_ROOT=$ROM_ROOT"

log "RETROARCH=$RETROARCH"
log "CORE_DIR=$CORE_DIR"

log "============================================================"

# ------------------------------------------------------------
# Check OMG collection
# ------------------------------------------------------------
if [ ! -d "/roms/omg-collection" ]; then
    log "============================================================"
    log "OMG COLLECTION NOT FOUND"
    log "Expected directory:"
    log "/roms/omg-collection"
    log "Waiting for user to install the OMG collection."
    log "============================================================"

    show_message \
"> Press POWER to Switch off the console.\n\n\
Copy the '/EASYROMS/omg-collection' in the EASYROMS partition.\n\n
> Reboot the console." \

    # Keep the service attached to the console until the user reboots.
    while true; do
        sleep 3600
    done
fi

# ------------------------------------------------------------
# First boot installation
# ------------------------------------------------------------
if [ ! -f "$INSTALLED_FLAG" ]; then

    log "============================================================"
    log "OMG COLLECTION IS NOT INSTALLED"
    log "Starting installation."
    log "============================================================"

    if [ ! -f "$INSTALL_COLLECTION" ]; then
        error "Installation script not found:"
        error "$INSTALL_COLLECTION"
        exit 1
    fi

    log "Running installation script:"
    log "$INSTALL_COLLECTION"

    if ! /bin/bash "$INSTALL_COLLECTION"; then
        error "OMG installation failed."
        exit 1
    fi

    if [ ! -f "$INSTALLED_FLAG" ]; then
        error "Installation script completed but installation flag"
        error "was not created:"
        error "$INSTALLED_FLAG"
        exit 1
    fi

    log "OMG installation completed successfully."
else
    log "OMG is already installed."
fi

# ------------------------------------------------------------
# Setting max performance
# ------------------------------------------------------------
if [ "${OMG_CONFIG_VALUES[enable_cpu_max_performance]:-false}" = "true" ]; then
    log "Setting CPU governor to max performance."

    for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
        if [ -w "$f" ]; then
            if echo performance > "$f" 2>/dev/null; then
                log "Governor set to performance:"
                log "$f"
            else
                log "Unable to set governor:"
                log "$f"
            fi
        fi
    done
else
    log "CPU max performance is disabled in omg.cfg."
fi

# ------------------------------------------------------------
# Boot counter
# ------------------------------------------------------------
if [ -f "$BOOT_COUNT_FILE" ]; then
    BOOT_COUNT=$(cat "$BOOT_COUNT_FILE" 2>/dev/null)
else
    BOOT_COUNT=0
fi

if ! [[ "$BOOT_COUNT" =~ ^[0-9]+$ ]]; then
    BOOT_COUNT=0
fi

BOOT_COUNT=$((BOOT_COUNT + 1))

if ! echo "$BOOT_COUNT" > "$BOOT_COUNT_FILE"; then
    error "Unable to update boot counter:"
    error "$BOOT_COUNT_FILE"
    exit 1
fi

# Force filesystem buffers to disk.
sync

log "Boot count: $BOOT_COUNT"
log "Boot counter phase completed after $(elapsed)."

# ------------------------------------------------------------
# ROM selection
# ------------------------------------------------------------
ROM=""

# ------------------------------------------------------------
# Every second boot:
# global random rotation
# ------------------------------------------------------------
if [ $((BOOT_COUNT % 2)) -eq 0 ]; then
    log "Alternative boot - Selecting next ROM from global random rotation."

    if ! select_random_rotation_rom; then
        log "Random rotation unavailable."
        log "Falling back to first ROM in configured sort order."
        ROM=$(find_first_rom)
    fi
else
    log "Normal boot - selecting first ROM in configured sort order."
    ROM=$(find_first_rom)
fi

log "ROM selection completed after $(elapsed)."

# ------------------------------------------------------------
# Check ROM
# ------------------------------------------------------------
if [ -z "$ROM" ]; then
    error "No ROM found."
    error "Searched:"
    error "$ROM_ROOT/<core>/ (supported ROM files)"
    exit 1
fi

log "Selected ROM:"
log "$ROM"

# ------------------------------------------------------------
# Select core
# ------------------------------------------------------------
if ! select_core; then
    exit 1
fi

log "Final core selection:"
log "ROM=$ROM"
log "CORE=$CORE"

# ------------------------------------------------------------
# Check RetroArch
# ------------------------------------------------------------
if [ ! -x "$RETROARCH" ]; then
    error "RetroArch not found or not executable:"
    error "$RETROARCH"
    exit 1
fi

log "RetroArch executable exists and is executable."

# ------------------------------------------------------------
# Check selected core
# ------------------------------------------------------------
if [ ! -f "$CORE" ]; then
    error "Selected core not found:"
    error "$CORE"
    exit 1
fi

log "Selected core exists:"
log "$CORE"

# ------------------------------------------------------------
# Check RetroArch configuration
# ------------------------------------------------------------
if [ ! -f "$RETROARCH_CONFIG" ]; then
    error "RetroArch configuration not found:"
    error "$RETROARCH_CONFIG"
    exit 1
fi

log "RetroArch configuration exists:"
log "$RETROARCH_CONFIG"

# ------------------------------------------------------------
# Start RetroArch
# ------------------------------------------------------------
log "============================================================"
log "STARTING RETROARCH"
log "============================================================"

log "Timestamp: $(timestamp)"
log "Elapsed since script start: $(elapsed)"

log "RETROARCH=$RETROARCH"
log "Config=$RETROARCH_CONFIG"
log "CORE=$CORE"
log "ROM=$ROM"

log "============================================================"

# ------------------------------------------------------------
# RetroArch environment
# ------------------------------------------------------------
log "Launching RetroArch."

export HOME=/home/ark
export USER=root
export LOGNAME=root
export TERM=linux

if [ "$LOG_ENABLED" = "true" ]; then
    "$RETROARCH" \
        --verbose \
        -c "$RETROARCH_CONFIG" \
        -L "$CORE" \
        "$ROM" \
        >> "$LOG_FILE" 2>&1
else
    "$RETROARCH" \
        -c "$RETROARCH_CONFIG" \
        -L "$CORE" \
        "$ROM" \
        > /dev/null 2>&1
fi

RETROARCH_EXIT=$?

log "============================================================"
log "RetroArch exited."
log "============================================================"

log "Timestamp: $(timestamp)"
log "Elapsed since script start: $(elapsed)"
log "RetroArch exit code: $RETROARCH_EXIT"

log "============================================================"

exit "$RETROARCH_EXIT"
