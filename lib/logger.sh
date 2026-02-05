#!/bin/bash
# lib/logger.sh - Logging library
# Provides structured logging with levels and rotation

# Log levels
declare -r LOG_LEVEL_DEBUG=0
declare -r LOG_LEVEL_INFO=1
declare -r LOG_LEVEL_WARN=2
declare -r LOG_LEVEL_ERROR=3

# Color codes
declare -r COLOR_RESET='\033[0m'
declare -r COLOR_DEBUG='\033[0;36m'  # Cyan
declare -r COLOR_INFO='\033[0;32m'   # Green
declare -r COLOR_WARN='\033[0;33m'   # Yellow
declare -r COLOR_ERROR='\033[0;31m'  # Red

# Get numeric log level
function log::get_level() {
    case "${WM_LOG_LEVEL:-INFO}" in
        DEBUG) echo $LOG_LEVEL_DEBUG ;;
        INFO)  echo $LOG_LEVEL_INFO ;;
        WARN)  echo $LOG_LEVEL_WARN ;;
        ERROR) echo $LOG_LEVEL_ERROR ;;
        *)     echo $LOG_LEVEL_INFO ;;
    esac
}

# Internal logging function
function log::write() {
    local level="$1"
    local level_num="$2"
    local color="$3"
    shift 3
    local message="$*"
    
    local current_level
    current_level=$(log::get_level)
    
    # Skip if below log level
    if [[ $level_num -lt $current_level ]]; then
        return 0
    fi
    
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    local log_entry="[${timestamp}] [${level}] ${message}"
    
    # Write to log file
    if [[ -n "${WM_LOG_FILE:-}" ]]; then
        echo "$log_entry" >> "$WM_LOG_FILE" 2>/dev/null || {
            echo "Warning: Failed to write to log file" >&2
        }
    fi
    
    # Write to console with color
    if [[ -t 1 ]]; then
        echo -e "${color}${log_entry}${COLOR_RESET}"
    else
        echo "$log_entry"
    fi
}

# Public logging functions
function log::debug() {
    log::write "DEBUG" $LOG_LEVEL_DEBUG "$COLOR_DEBUG" "$@"
}

function log::info() {
    log::write "INFO" $LOG_LEVEL_INFO "$COLOR_INFO" "$@"
}

function log::warn() {
    log::write "WARN" $LOG_LEVEL_WARN "$COLOR_WARN" "$@"
}

function log::error() {
    log::write "ERROR" $LOG_LEVEL_ERROR "$COLOR_ERROR" "$@"
}

function log::success() {
    log::write "INFO" $LOG_LEVEL_INFO "$COLOR_INFO" "✅ $*"
}

function log::fail() {
    log::write "ERROR" $LOG_LEVEL_ERROR "$COLOR_ERROR" "❌ $*"
}

# Initialize logging
function log::init() {
    local log_dir
    log_dir=$(dirname "${WM_LOG_FILE}")
    
    if [[ ! -d "$log_dir" ]]; then
        mkdir -p "$log_dir" 2>/dev/null || {
            echo "Warning: Could not create log directory: $log_dir" >&2
            return 1
        }
    fi
    
    if [[ ! -f "$WM_LOG_FILE" ]]; then
        touch "$WM_LOG_FILE" 2>/dev/null || {
            echo "Warning: Could not create log file: $WM_LOG_FILE" >&2
            return 1
        }
        chmod 640 "$WM_LOG_FILE" 2>/dev/null
    fi
    
    # Rotate log if too large (>100MB)
    if [[ -f "$WM_LOG_FILE" ]]; then
        local size
        size=$(stat -f%z "$WM_LOG_FILE" 2>/dev/null || stat -c%s "$WM_LOG_FILE" 2>/dev/null || echo 0)
        if [[ $size -gt 104857600 ]]; then
            log::rotate
        fi
    fi
    
    log::debug "Logging initialized: $WM_LOG_FILE"
}

# Rotate log file
function log::rotate() {
    if [[ ! -f "$WM_LOG_FILE" ]]; then
        return 0
    fi
    
    local timestamp
    timestamp=$(date '+%Y%m%d_%H%M%S')
    local rotated="${WM_LOG_FILE}.${timestamp}"
    
    mv "$WM_LOG_FILE" "$rotated" 2>/dev/null || {
        echo "Warning: Could not rotate log file" >&2
        return 1
    }
    
    gzip "$rotated" 2>/dev/null &
    
    touch "$WM_LOG_FILE"
    chmod 640 "$WM_LOG_FILE"
    
    # Clean old logs (keep last 30 days)
    find "$(dirname "$WM_LOG_FILE")" -name "$(basename "$WM_LOG_FILE").*.gz" -mtime +30 -delete 2>/dev/null
}

# Log command execution
function log::cmd() {
    local cmd="$*"
    log::debug "Executing: $cmd"
    
    local output
    local exit_code
    
    if [[ "${WM_VERBOSE:-false}" == "true" ]]; then
        eval "$cmd" 2>&1 | tee -a "$WM_LOG_FILE"
        exit_code=${PIPESTATUS[0]}
    else
        output=$(eval "$cmd" 2>&1)
        exit_code=$?
        if [[ $exit_code -ne 0 ]]; then
            log::error "Command failed (exit code: $exit_code): $cmd"
            log::error "Output: $output"
        fi
    fi
    
    return $exit_code
}
