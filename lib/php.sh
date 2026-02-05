#!/bin/bash
# lib/php.sh - PHP-FPM management library

LIB_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$LIB_DIR/logger.sh"
source "$LIB_DIR/validator.sh"

# Get installed PHP versions
function php::get_installed_versions() {
    local versions=()
    
    # Scan for PHP-FPM sockets
    for socket in /run/php/php*-fpm.sock; do
        if [[ -S "$socket" ]]; then
            local version
            version=$(basename "$socket" | sed -n 's/php\([0-9]\+\.[0-9]\+\)-fpm.sock/\1/p')
            if [[ -n "$version" ]]; then
                versions+=("$version")
            fi
        fi
    done
    
    # Remove duplicates and sort
    printf '%s\n' "${versions[@]}" | sort -V | uniq
}

# Check if PHP version is installed
function php::version_exists() {
    local version="$1"
    
    validator::php_version "$version" || return 1
    
    local socket="${WM_PHP_RUN_DIR}/php${version}-fpm.sock"
    
    [[ -S "$socket" ]]
}

# Get PHP-FPM service name
function php::get_service_name() {
    local version="$1"
    echo "php${version}-fpm"
}

# Check if PHP-FPM service is running
function php::service_running() {
    local version="$1"
    local service
    service=$(php::get_service_name "$version")
    
    systemctl is-active --quiet "$service"
}

# Start PHP-FPM service
function php::start_service() {
    local version="$1"
    local service
    service=$(php::get_service_name "$version")
    
    log::info "Starting PHP-FPM service: $service"
    
    if systemctl start "$service" 2>&1; then
        log::success "Service started: $service"
        return 0
    else
        log::error "Failed to start service: $service"
        return 1
    fi
}

# Reload PHP-FPM service
function php::reload_service() {
    local version="$1"
    local service
    service=$(php::get_service_name "$version")
    
    log::info "Reloading PHP-FPM service: $service"
    
    if systemctl reload "$service" 2>&1; then
        log::success "Service reloaded: $service"
        return 0
    else
        log::error "Failed to reload service: $service"
        return 1
    fi
}

# Create PHP-FPM pool configuration
function php::create_pool() {
    local domain="$1"
    local site_user="$2"
    local php_version="$3"
    local site_path="$4"
    
    validator::domain "$domain" || return 1
    validator::username "$site_user" || return 1
    validator::php_version "$php_version" || return 1
    validator::path "$site_path" || return 1
    
    # Normalize version
    php_version="${php_version#php}"
    
    local pool_dir="${WM_PHP_FPM_BASE}/${php_version}/fpm/pool.d"
    local pool_file="${pool_dir}/${domain}.conf"
    local socket="${WM_PHP_RUN_DIR}/php${php_version}-fpm-${domain}.sock"
    
    if [[ ! -d "$pool_dir" ]]; then
        log::error "PHP-FPM pool directory not found: $pool_dir"
        return 1
    fi
    
    # Check if service is running
    if ! php::service_running "$php_version"; then
        log::warn "PHP-FPM service not running: php${php_version}-fpm"
        if ! php::start_service "$php_version"; then
            return 1
        fi
    fi
    
    if [[ -f "$pool_file" ]]; then
        log::warn "PHP-FPM pool already exists: $pool_file"
        echo "$socket"
        return 0
    fi
    
    log::info "Creating PHP-FPM pool for $domain (PHP $php_version)"
    
    # Create required directories
    mkdir -p "${site_path}/tmp" "${site_path}/sessions" || {
        log::error "Failed to create PHP directories"
        return 1
    }
    
    chown -R "${site_user}:${site_user}" "${site_path}/tmp" "${site_path}/sessions"
    chmod 700 "${site_path}/tmp" "${site_path}/sessions"
    
    # Create pool configuration
    cat > "$pool_file" <<EOF
; PHP-FPM pool for ${domain}
; Created by Website Manager v${WM_VERSION}

[${domain}]
; User and group
user = ${site_user}
group = ${site_user}

; Socket configuration
listen = ${socket}
listen.owner = www-data
listen.group = www-data
listen.mode = 0660

; Process manager settings
pm = ondemand
pm.max_children = 10
pm.process_idle_timeout = 10s
pm.max_requests = 500

; Security: Open basedir restriction
php_admin_value[open_basedir] = ${site_path}:/tmp:/usr/share/php

; Security: Temporary directories
php_admin_value[upload_tmp_dir] = ${site_path}/tmp
php_admin_value[session.save_path] = ${site_path}/sessions

; Security: Disable dangerous features
php_admin_flag[allow_url_fopen] = off
php_admin_flag[allow_url_include] = off
php_admin_flag[expose_php] = off
php_admin_flag[display_errors] = off
php_admin_value[log_errors] = on
php_admin_value[error_log] = ${site_path}/tmp/php-errors.log

; Security: Disable dangerous functions
php_admin_value[disable_functions] = exec,passthru,shell_exec,system,proc_open,popen,curl_exec,curl_multi_exec,parse_ini_file,show_source,highlight_file,phpinfo

; Resource limits
php_admin_value[max_execution_time] = ${WM_PHP_MAX_EXECUTION_TIME}
php_admin_value[max_input_time] = ${WM_PHP_MAX_EXECUTION_TIME}
php_admin_value[memory_limit] = ${WM_PHP_MEMORY_LIMIT}
php_admin_value[post_max_size] = ${WM_PHP_POST_MAX_SIZE}
php_admin_value[upload_max_filesize] = ${WM_PHP_UPLOAD_MAX_SIZE}

; Additional settings
php_admin_value[max_input_vars] = 5000
php_admin_value[default_charset] = UTF-8
php_admin_value[date.timezone] = UTC
EOF
    
    # Test and reload PHP-FPM
    if php::reload_service "$php_version"; then
        log::success "PHP-FPM pool created: $socket"
        echo "$socket"
        return 0
    else
        log::error "Failed to reload PHP-FPM, removing pool file"
        rm -f "$pool_file"
        return 1
    fi
}

# Remove PHP-FPM pool
function php::remove_pool() {
    local domain="$1"
    local php_version="$2"
    
    validator::domain "$domain" || return 1
    validator::php_version "$php_version" || return 1
    
    php_version="${php_version#php}"
    
    local pool_file="${WM_PHP_FPM_BASE}/${php_version}/fpm/pool.d/${domain}.conf"
    
    if [[ ! -f "$pool_file" ]]; then
        log::warn "Pool file not found: $pool_file"
        return 0
    fi
    
    log::info "Removing PHP-FPM pool: $pool_file"
    
    rm -f "$pool_file" || {
        log::error "Failed to remove pool file"
        return 1
    }
    
    php::reload_service "$php_version" || log::warn "Failed to reload PHP-FPM"
    
    log::success "PHP-FPM pool removed"
    return 0
}

# Change PHP version for a site
function php::change_version() {
    local domain="$1"
    local old_version="$2"
    local new_version="$3"
    local site_user="$4"
    local site_path="$5"
    
    validator::domain "$domain" || return 1
    validator::php_version "$old_version" || return 1
    validator::php_version "$new_version" || return 1
    
    log::info "Changing PHP version: $old_version → $new_version for $domain"
    
    # Create new pool
    local new_socket
    new_socket=$(php::create_pool "$domain" "$site_user" "$new_version" "$site_path") || {
        log::error "Failed to create new PHP-FPM pool"
        return 1
    }
    
    # Remove old pool
    php::remove_pool "$domain" "$old_version" || log::warn "Failed to remove old pool"
    
    log::success "PHP version changed successfully"
    echo "$new_socket"
    return 0
}

# Get pool status
function php::get_pool_status() {
    local domain="$1"
    local php_version="$2"
    
    validator::domain "$domain" || return 1
    validator::php_version "$php_version" || return 1
    
    php_version="${php_version#php}"
    
    local socket="${WM_PHP_RUN_DIR}/php${php_version}-fpm-${domain}.sock"
    
    if [[ -S "$socket" ]]; then
        echo "active"
        return 0
    else
        echo "inactive"
        return 1
    fi
}

# List all pools for a version
function php::list_pools() {
    local php_version="$1"
    
    validator::php_version "$php_version" || return 1
    
    php_version="${php_version#php}"
    
    local pool_dir="${WM_PHP_FPM_BASE}/${php_version}/fpm/pool.d"
    
    if [[ ! -d "$pool_dir" ]]; then
        log::error "Pool directory not found: $pool_dir"
        return 1
    fi
    
    find "$pool_dir" -name "*.conf" -type f -exec basename {} .conf \;
}

# Get PHP version info
function php::get_version_info() {
    local php_version="$1"
    
    validator::php_version "$php_version" || return 1
    
    if command -v "php${php_version}" &>/dev/null; then
        "php${php_version}" -v | head -n 1
    else
        log::error "PHP ${php_version} binary not found"
        return 1
    fi
}

# Check required PHP modules
function php::check_modules() {
    local php_version="$1"
    shift
    local required_modules=("$@")
    
    validator::php_version "$php_version" || return 1
    
    local missing=()
    
    for module in "${required_modules[@]}"; do
        if ! "php${php_version}" -m 2>/dev/null | grep -qi "^${module}$"; then
            missing+=("$module")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        log::error "Missing PHP modules for ${php_version}: ${missing[*]}"
        return 1
    fi
    
    log::success "All required PHP modules are installed"
    return 0
}

# Interactive PHP version selection
function php::select_version() {
    local versions=()
    local sockets=()
    
    # Get installed versions
    mapfile -t versions < <(php::get_installed_versions)
    
    if [[ ${#versions[@]} -eq 0 ]]; then
        log::error "No PHP-FPM installations found"
        echo "Please install PHP-FPM first (e.g., apt install php8.2-fpm)"
        return 1
    fi
    
    # Generate socket paths
    for version in "${versions[@]}"; do
        sockets+=("${WM_PHP_RUN_DIR}/php${version}-fpm.sock")
    done
    
    echo ""
    echo "=== Available PHP Versions ==="
    for i in "${!versions[@]}"; do
        local status="✓"
        if ! php::service_running "${versions[$i]}"; then
            status="✗"
        fi
        echo "  $((i+1)). PHP ${versions[$i]} ($status ${sockets[$i]})"
    done
    echo ""
    
    local choice
    while true; do
        read -r -p "Select PHP version (1-${#versions[@]}): " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#versions[@]})); then
            local selected_version="${versions[$((choice-1))]}"
            local selected_socket="${sockets[$((choice-1))]}"
            
            log::info "Selected: PHP ${selected_version}"
            
            echo "$selected_version"
            return 0
        else
            echo "Invalid choice. Please enter a number between 1 and ${#versions[@]}"
        fi
    done
}
