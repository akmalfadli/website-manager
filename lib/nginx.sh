#!/bin/bash
# lib/nginx.sh - Nginx management library

LIB_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$LIB_DIR/logger.sh"
source "$LIB_DIR/validator.sh"

# Test nginx configuration
function nginx::test() {
    log::debug "Testing nginx configuration"
    
    if nginx -t 2>&1; then
        log::success "Nginx configuration is valid"
        return 0
    else
        log::error "Nginx configuration test failed"
        return 1
    fi
}

# Reload nginx
function nginx::reload() {
    log::info "Reloading nginx"
    
    if ! nginx::test; then
        log::error "Cannot reload nginx - configuration is invalid"
        return 1
    fi
    
    if systemctl reload nginx 2>&1; then
        log::success "Nginx reloaded successfully"
        return 0
    else
        log::error "Failed to reload nginx"
        return 1
    fi
}

# Create nginx site configuration
function nginx::create_site() {
    local domain="$1"
    local site_path="$2"
    local php_socket="$3"
    local site_type="${4:-laravel}"  # laravel, wordpress, static, custom
    
    validator::domain "$domain" || return 1
    validator::path "$site_path" || return 1
    
    local conf_file="${WM_NGINX_SITES}/${domain}"
    local enabled_file="${WM_NGINX_ENABLED}/${domain}"
    
    if [[ -f "$conf_file" ]]; then
        log::warn "Nginx configuration already exists: $conf_file"
        return 1
    fi
    
    log::info "Creating nginx configuration for $domain (type: $site_type)"
    
    # Determine document root
    local doc_root="$site_path"
    case "$site_type" in
        laravel)
            doc_root="${site_path}/public"
            ;;
        wordpress)
            doc_root="$site_path"
            ;;
        static)
            doc_root="$site_path"
            ;;
    esac
    
    # Create configuration based on type
    case "$site_type" in
        laravel)
            nginx::create_laravel_config "$domain" "$doc_root" "$php_socket" "$conf_file"
            ;;
        wordpress)
            nginx::create_wordpress_config "$domain" "$doc_root" "$php_socket" "$conf_file"
            ;;
        static)
            nginx::create_static_config "$domain" "$doc_root" "$conf_file"
            ;;
        *)
            nginx::create_generic_config "$domain" "$doc_root" "$php_socket" "$conf_file"
            ;;
    esac
    
    # Enable site
    ln -sf "$conf_file" "$enabled_file" || {
        log::error "Failed to enable site"
        rm -f "$conf_file"
        return 1
    }
    
    # Test configuration
    if nginx::test; then
        nginx::reload
        log::success "Nginx site created: $domain"
        return 0
    else
        log::error "Nginx configuration test failed, removing configuration"
        rm -f "$conf_file" "$enabled_file"
        return 1
    fi
}

# Create Laravel nginx config
function nginx::create_laravel_config() {
    local domain="$1"
    local doc_root="$2"
    local php_socket="$3"
    local conf_file="$4"
    
    cat > "$conf_file" <<EOF
# Laravel Site: ${domain}
# Created by Website Manager v${WM_VERSION}

server {
    listen 80;
    listen [::]:80;
    server_name ${domain} www.${domain};
    
    root ${doc_root};
    index index.php index.html index.htm;
    
    charset utf-8;
    
    # Logging
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "no-referrer-when-downgrade" always;
    
    # Laravel routes
    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }
    
    # Deny access to hidden files
    location ~ /\.(?!well-known).* {
        deny all;
        access_log off;
        log_not_found off;
    }
    
    # Deny access to sensitive files
    location ~* \.(env|log|sql|sqlite|bak|zip|tar|gz|rar|7z|gitignore|htaccess|htpasswd)$ {
        deny all;
        access_log off;
        log_not_found off;
    }
    
    # Deny PHP execution in upload directories
    location ~* ^/(storage|uploads?|public/uploads?)/.*\.(php|phtml|php3|php4|php5|phps|phar)$ {
        deny all;
        access_log off;
        log_not_found off;
    }
    
    # PHP handling
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${php_socket};
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        fastcgi_param DOCUMENT_ROOT \$realpath_root;
        
        # Timeouts
        fastcgi_read_timeout 300;
        fastcgi_send_timeout 300;
        
        # Buffer sizes
        fastcgi_buffer_size 128k;
        fastcgi_buffers 256 16k;
        fastcgi_busy_buffers_size 256k;
    }
    
    # Deny access to .ht files
    location ~ /\.ht {
        deny all;
    }
    
    # Static files caching
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|svg|woff|woff2|ttf|eot)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }
    
    # Disable access to xmlrpc.php
    location = /xmlrpc.php {
        deny all;
        access_log off;
        log_not_found off;
    }
}
EOF
}

# Create WordPress nginx config
function nginx::create_wordpress_config() {
    local domain="$1"
    local doc_root="$2"
    local php_socket="$3"
    local conf_file="$4"
    
    cat > "$conf_file" <<EOF
# WordPress Site: ${domain}
# Created by Website Manager v${WM_VERSION}

server {
    listen 80;
    listen [::]:80;
    server_name ${domain} www.${domain};
    
    root ${doc_root};
    index index.php index.html;
    
    # Logging
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    
    # WordPress permalinks
    location / {
        try_files \$uri \$uri/ /index.php?\$args;
    }
    
    # Deny access to hidden files
    location ~ /\.(?!well-known).* {
        deny all;
    }
    
    # Deny access to sensitive files
    location ~* \.(env|log|sql|bak|zip|tar|gz)$ {
        deny all;
    }
    
    # Deny PHP in uploads
    location ~* ^/wp-content/uploads/.*\.(php|phtml|php3|php4|php5|phps)$ {
        deny all;
    }
    
    # PHP handling
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${php_socket};
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        fastcgi_read_timeout 300;
    }
    
    # Deny access to wp-config.php
    location = /wp-config.php {
        deny all;
    }
    
    # Static files caching
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|svg|woff|woff2)$ {
        expires 1y;
        add_header Cache-Control "public";
    }
    
    # Disable xmlrpc.php
    location = /xmlrpc.php {
        deny all;
    }
}
EOF
}

# Create static site nginx config
function nginx::create_static_config() {
    local domain="$1"
    local doc_root="$2"
    local conf_file="$3"
    
    cat > "$conf_file" <<EOF
# Static Site: ${domain}
# Created by Website Manager v${WM_VERSION}

server {
    listen 80;
    listen [::]:80;
    server_name ${domain} www.${domain};
    
    root ${doc_root};
    index index.html index.htm;
    
    # Logging
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    
    location / {
        try_files \$uri \$uri/ =404;
    }
    
    # Deny access to hidden files
    location ~ /\.(?!well-known).* {
        deny all;
    }
    
    # Static files caching
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|svg|woff|woff2)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}
EOF
}

# Create generic PHP site config
function nginx::create_generic_config() {
    local domain="$1"
    local doc_root="$2"
    local php_socket="$3"
    local conf_file="$4"
    
    cat > "$conf_file" <<EOF
# PHP Site: ${domain}
# Created by Website Manager v${WM_VERSION}

server {
    listen 80;
    listen [::]:80;
    server_name ${domain} www.${domain};
    
    root ${doc_root};
    index index.php index.html index.htm;
    
    # Logging
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    
    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }
    
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${php_socket};
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
    }
    
    location ~ /\. {
        deny all;
    }
}
EOF
}

# Remove nginx site
function nginx::remove_site() {
    local domain="$1"
    
    validator::domain "$domain" || return 1
    
    local conf_file="${WM_NGINX_SITES}/${domain}"
    local enabled_file="${WM_NGINX_ENABLED}/${domain}"
    
    log::info "Removing nginx configuration for: $domain"
    
    # Backup before removal
    if [[ -f "$conf_file" ]]; then
        local backup_dir="${WM_BACKUP_PATH}/nginx"
        mkdir -p "$backup_dir"
        cp "$conf_file" "${backup_dir}/${domain}_$(date +%Y%m%d_%H%M%S).conf.bak"
    fi
    
    rm -f "$enabled_file" "$conf_file"
    
    nginx::reload || log::warn "Failed to reload nginx"
    
    log::success "Nginx configuration removed: $domain"
    return 0
}

# Update PHP socket in nginx config
function nginx::update_php_socket() {
    local domain="$1"
    local old_socket="$2"
    local new_socket="$3"
    
    validator::domain "$domain" || return 1
    
    local conf_file="${WM_NGINX_SITES}/${domain}"
    
    if [[ ! -f "$conf_file" ]]; then
        log::error "Nginx configuration not found: $conf_file"
        return 1
    fi
    
    log::info "Updating PHP socket in nginx config: $domain"
    
    # Backup
    cp "$conf_file" "${conf_file}.bak"
    
    # Update socket
    sed -i "s|${old_socket}|${new_socket}|g" "$conf_file" || {
        log::error "Failed to update socket"
        mv "${conf_file}.bak" "$conf_file"
        return 1
    }
    
    # Test and reload
    if nginx::test; then
        rm -f "${conf_file}.bak"
        nginx::reload
        log::success "PHP socket updated in nginx config"
        return 0
    else
        log::error "Nginx test failed after socket update, restoring backup"
        mv "${conf_file}.bak" "$conf_file"
        return 1
    fi
}

# Check if site is configured
function nginx::site_exists() {
    local domain="$1"
    
    [[ -f "${WM_NGINX_SITES}/${domain}" ]]
}

# Get nginx status
function nginx::status() {
    systemctl status nginx --no-pager
}

# Get nginx version
function nginx::version() {
    nginx -v 2>&1 | cut -d'/' -f2
}
