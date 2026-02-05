#!/bin/bash
# lib/site.sh - Site operations module

LIB_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$LIB_DIR/logger.sh"
source "$LIB_DIR/validator.sh"
source "$LIB_DIR/database.sh"
source "$LIB_DIR/mysql.sh"
source "$LIB_DIR/php.sh"
source "$LIB_DIR/nginx.sh"

# Create site user
function site::create_user() {
    local domain="$1"
    local site_path="$2"
    
    validator::domain "$domain" || return 1
    validator::path "$site_path" || return 1
    
    local suffix
    # Parse username from domain
    if [[ "$domain" == *.digidesa.id ]]; then
        local left="${domain%.digidesa.id}"
        if [[ "$left" == *.* ]]; then
            suffix="${left#*.}"
        else
            suffix="$left"
        fi
    else
        suffix="${domain%%.*}"
    fi
    
    # Sanitize
    suffix=$(echo "$suffix" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-_')
    
    if [[ -z "$suffix" ]]; then
        log::error "Cannot parse username from domain: $domain"
        return 1
    fi
    
    # Ensure starts with letter or underscore
    if [[ ! "$suffix" =~ ^[a-z_] ]]; then
        suffix="_${suffix}"
    fi
    
    local username="${WM_USER_PREFIX}${suffix}"
    
    validator::username "$username" || return 1
    
    # Check if www-data group exists
    if ! getent group "${WM_WWW_GROUP}" >/dev/null 2>&1; then
        log::error "Group '${WM_WWW_GROUP}' not found"
        return 1
    fi
    
    # Create user if not exists
    if id "$username" >/dev/null 2>&1; then
        log::info "User already exists: $username"
    else
        log::info "Creating system user: $username"
        adduser --system --group --home "$site_path" --shell /usr/sbin/nologin "$username" || {
            log::error "Failed to create user: $username"
            return 1
        }
        log::success "User created: $username"
    fi
    
    # Add to www-data group
    usermod -aG "${WM_WWW_GROUP}" "$username" || {
        log::error "Failed to add user to group"
        return 1
    }
    
    log::success "User configured: $username"
    echo "$username"
    return 0
}

# Set file permissions
function site::set_permissions() {
    local site_path="$1"
    local site_user="$2"
    
    validator::path "$site_path" || return 1
    validator::username "$site_user" || return 1
    
    log::info "Setting file permissions for: $site_path"
    
    # Set ownership
    chown -R "${site_user}:${WM_WWW_GROUP}" "$site_path" || {
        log::error "Failed to set ownership"
        return 1
    }
    
    # Set directory permissions
    find "$site_path" -type d -exec chmod 750 {} \; 2>/dev/null || {
        log::warn "Failed to set directory permissions"
    }
    
    # Set file permissions
    find "$site_path" -type f -exec chmod 640 {} \; 2>/dev/null || {
        log::warn "Failed to set file permissions"
    }
    
    # Special permissions for writable directories
    for dir in "storage" "storage/logs" "storage/framework" "storage/app" "bootstrap/cache" "public/uploads"; do
        if [[ -d "${site_path}/${dir}" ]]; then
            chmod -R 770 "${site_path}/${dir}"
            log::debug "Set writable: ${dir}"
        fi
    done
    
    log::success "File permissions set"
    return 0
}

# Create site
function site::create() {
    local site_name="$1"
    local domain="$2"
    local db_name="$3"
    local db_user="$4"
    local db_password="$5"
    local php_version="$6"
    local site_type="${7:-laravel}"
    local ssl_email="${8:-}"
    
    # Validate all inputs
    validator::site_name "$site_name" || return 1
    validator::domain "$domain" || return 1
    validator::db_name "$db_name" || return 1
    validator::username "$db_user" || return 1
    validator::password "$db_password" || return 1
    validator::php_version "$php_version" || return 1
    
    if [[ -n "$ssl_email" ]]; then
        validator::email "$ssl_email" || return 1
    fi
    
    # Check if site already exists
    if db::site_exists "$domain"; then
        log::error "Site already exists: $domain"
        return 1
    fi
    
    # Check site limit
    local site_count
    site_count=$(db::get_site_count)
    if [[ $site_count -ge ${WM_MAX_SITES} ]]; then
        log::error "Maximum site limit reached: ${WM_MAX_SITES}"
        return 1
    fi
    
    # Check disk space
    validator::disk_space "${WM_WWW_PATH}" "${WM_MIN_DISK_SPACE_MB}" || return 1
    
    local site_path="${WM_WWW_PATH}/${domain}"
    
    # Rollback variables
    local created_dir=false
    local created_user=false
    local created_db=false
    local created_db_user=false
    local created_fpm=false
    local created_nginx=false
    local site_user=""
    
    # Rollback function
    function rollback() {
        log::error "Rolling back site creation..."
        
        [[ $created_nginx == true ]] && nginx::remove_site "$domain"
        [[ $created_fpm == true ]] && php::remove_pool "$domain" "$php_version"
        [[ $created_db_user == true ]] && mysql::drop_user "$db_user"
        [[ $created_db == true ]] && mysql::drop_database "$db_name"
        [[ $created_dir == true ]] && rm -rf "$site_path"
        [[ $created_user == true ]] && [[ -n "$site_user" ]] && userdel "$site_user" 2>/dev/null
        
        log::error "Rollback completed"
        return 1
    }
    
    trap rollback ERR
    
    log::info "Creating website: $domain"
    
    # Create site directory
    log::info "Creating site directory..."
    mkdir -p "$site_path" || {
        log::error "Failed to create site directory"
        return 1
    }
    created_dir=true
    
    # Create subdirectories for Laravel
    if [[ "$site_type" == "laravel" ]]; then
        mkdir -p "${site_path}/public" "${site_path}/storage" "${site_path}/bootstrap/cache"
    fi
    
    # Create site user
    log::info "Creating site user..."
    site_user=$(site::create_user "$domain" "$site_path") || {
        log::error "Failed to create site user"
        return 1
    }
    created_user=true
    
    # Create MySQL database
    log::info "Creating MySQL database..."
    mysql::create_database "$db_name" || {
        log::error "Failed to create database"
        return 1
    }
    created_db=true
    
    # Create MySQL user
    log::info "Creating MySQL user..."
    mysql::create_user "$db_user" "$db_password" "$db_name" || {
        log::error "Failed to create database user"
        return 1
    }
    created_db_user=true
    
    # Create PHP-FPM pool
    log::info "Creating PHP-FPM pool..."
    local php_socket
    php_socket=$(php::create_pool "$domain" "$site_user" "$php_version" "$site_path") || {
        log::error "Failed to create PHP-FPM pool"
        return 1
    }
    created_fpm=true
    
    # Create Nginx configuration
    log::info "Creating Nginx configuration..."
    nginx::create_site "$domain" "$site_path" "$php_socket" "$site_type" || {
        log::error "Failed to create Nginx configuration"
        return 1
    }
    created_nginx=true
    
    # Set file permissions
    site::set_permissions "$site_path" "$site_user" || log::warn "Failed to set permissions"
    
    # Setup SSL if email provided
    if [[ -n "$ssl_email" ]] && [[ "${WM_ENABLE_AUTO_SSL}" == "true" ]]; then
        log::info "Setting up SSL certificate..."
        if site::setup_ssl "$domain" "$ssl_email"; then
            log::success "SSL certificate installed"
        else
            log::warn "SSL certificate installation failed (site is still accessible via HTTP)"
        fi
    fi
    
    # Save to database
    log::info "Saving site information..."
    local site_id
    site_id=$(db::insert_site "$site_name" "$domain" "$db_name" "$db_user" "$php_version" "$site_user" "${USER:-system}") || {
        log::error "Failed to save site information"
        return 1
    }
    
    # Add metadata
    db::add_metadata "$site_id" "site_type" "$site_type"
    db::add_metadata "$site_id" "php_socket" "$php_socket"
    
    # Audit log
    db::audit "site_created" "$site_id" "${USER:-system}" "Domain: $domain, Type: $site_type, PHP: $php_version"
    
    trap - ERR
    
    log::success "Website created successfully: $domain"
    
    echo ""
    echo "=========================================="
    echo "✅ Website Created Successfully"
    echo "=========================================="
    echo "Domain:       $domain"
    echo "Site Name:    $site_name"
    echo "Type:         $site_type"
    echo "Path:         $site_path"
    echo "Linux User:   $site_user"
    echo "Database:     $db_name"
    echo "DB User:      $db_user"
    echo "PHP Version:  $php_version"
    echo "PHP Socket:   $php_socket"
    echo "=========================================="
    
    return 0
}

# Setup SSL certificate
function site::setup_ssl() {
    local domain="$1"
    local email="$2"
    
    validator::domain "$domain" || return 1
    validator::email "$email" || return 1
    
    log::info "Installing SSL certificate for: $domain"
    
    local staging_flag=""
    if [[ "${WM_CERTBOT_STAGING}" == "true" ]]; then
        staging_flag="--staging"
    fi
    
    if certbot --nginx -d "$domain" -d "www.${domain}" \
        --non-interactive \
        --agree-tos \
        -m "$email" \
        $staging_flag 2>&1; then
        log::success "SSL certificate installed for: $domain"
        return 0
    else
        log::error "SSL certificate installation failed"
        return 1
    fi
}

# Renew SSL certificate
function site::renew_ssl() {
    local domain="$1"
    
    validator::domain "$domain" || return 1
    
    log::info "Renewing SSL certificate for: $domain"
    
    if certbot renew --cert-name "$domain" --quiet 2>&1; then
        nginx::reload
        log::success "SSL certificate renewed: $domain"
        return 0
    else
        log::error "SSL certificate renewal failed"
        return 1
    fi
}

# Delete site
function site::delete() {
    local domain="$1"
    local purge="${2:-false}"
    
    validator::domain "$domain" || return 1
    
    if ! db::site_exists "$domain"; then
        log::error "Site does not exist: $domain"
        return 1
    fi
    
    log::warn "Deleting website: $domain"
    
    # Get site information
    local db_name php_version site_user db_user
    db_name=$(db::get_field "$domain" "db_name")
    php_version=$(db::get_field "$domain" "php_version")
    site_user=$(db::get_field "$domain" "linux_user")
    db_user=$(db::get_field "$domain" "db_user")
    
    local site_path="${WM_WWW_PATH}/${domain}"
    
    # Remove Nginx configuration
    nginx::remove_site "$domain" || log::warn "Failed to remove Nginx config"
    
    # Remove PHP-FPM pool
    if [[ -n "$php_version" ]]; then
        php::remove_pool "$domain" "$php_version" || log::warn "Failed to remove PHP pool"
    fi
    
    # Drop database and user
    if [[ -n "$db_name" ]]; then
        mysql::drop_database "$db_name" || log::warn "Failed to drop database"
    fi
    
    if [[ -n "$db_user" ]]; then
        mysql::drop_user "$db_user" || log::warn "Failed to drop user"
    fi
    
    # Remove site directory
    if [[ -d "$site_path" ]]; then
        if [[ "$purge" == "true" ]]; then
            rm -rf "$site_path"
            log::success "Site directory removed: $site_path"
        else
            # Move to trash instead of deleting
            local trash_dir="${WM_BACKUP_PATH}/trash"
            mkdir -p "$trash_dir"
            mv "$site_path" "${trash_dir}/${domain}_$(date +%Y%m%d_%H%M%S)"
            log::success "Site directory moved to trash"
        fi
    fi
    
    # Remove user
    if [[ -n "$site_user" ]] && id "$site_user" &>/dev/null; then
        userdel "$site_user" 2>/dev/null || log::warn "Failed to remove user: $site_user"
    fi
    
    # Update database
    if [[ "$purge" == "true" ]]; then
        db::purge_site "$domain"
    else
        db::delete_site "$domain"
    fi
    
    # Audit log
    db::audit "site_deleted" "" "${USER:-system}" "Domain: $domain, Purge: $purge"
    
    log::success "Website deleted: $domain"
    return 0
}

# List sites
function site::list() {
    local format="${1:-table}"
    
    if [[ "$format" == "json" ]]; then
        db::list_sites "json"
    else
        echo ""
        echo "=== Active Websites ==="
        db::list_sites "table" | column -t -s '|'
        echo ""
    fi
}

# Get site info
function site::info() {
    local domain="$1"
    
    validator::domain "$domain" || return 1
    
    if ! db::site_exists "$domain"; then
        log::error "Site does not exist: $domain"
        return 1
    fi
    
    echo ""
    echo "=== Site Information: $domain ==="
    db::get_site "$domain" | while IFS='|' read -r id name dom db_name db_user php_ver status linux_user created_at updated_at created_by notes; do
        echo "ID:            $id"
        echo "Name:          $name"
        echo "Domain:        $dom"
        echo "Status:        $status"
        echo "Database:      $db_name"
        echo "DB User:       $db_user"
        echo "PHP Version:   $php_ver"
        echo "Linux User:    $linux_user"
        echo "Created:       $created_at"
        echo "Updated:       ${updated_at:-N/A}"
        echo "Created By:    ${created_by:-system}"
        echo "Notes:         ${notes:-N/A}"
    done
    echo ""
    
    # Show disk usage
    local site_path="${WM_WWW_PATH}/${domain}"
    if [[ -d "$site_path" ]]; then
        local size
        size=$(du -sh "$site_path" 2>/dev/null | cut -f1)
        echo "Disk Usage:    $size"
    fi
    
    # Show database size
    local db_name
    db_name=$(db::get_field "$domain" "db_name")
    if [[ -n "$db_name" ]]; then
        local db_size
        db_size=$(mysql::get_database_size "$db_name")
        echo "DB Size:       ${db_size} MB"
    fi
    
    echo ""
}
