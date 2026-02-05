#!/bin/bash
# lib/database.sh - Database operations library

# Load dependencies
LIB_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$LIB_DIR/logger.sh"
source "$LIB_DIR/validator.sh"

# Initialize SQLite database
function db::init() {
    local db_path="${WM_DB_PATH}"
    
    if [[ ! -f "$db_path" ]]; then
        log::info "Creating sites database: $db_path"
        
        local db_dir
        db_dir=$(dirname "$db_path")
        
        if [[ ! -d "$db_dir" ]]; then
            mkdir -p "$db_dir" || {
                log::error "Failed to create database directory: $db_dir"
                return 1
            }
        fi
        
        # Create database with schema
        sqlite3 "$db_path" <<'EOF' || {
            log::error "Failed to create database schema"
            return 1
        }
CREATE TABLE IF NOT EXISTS sites (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    domain TEXT UNIQUE NOT NULL,
    db_name TEXT,
    db_user TEXT,
    php_version TEXT,
    status TEXT DEFAULT 'active',
    linux_user TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    created_by TEXT,
    notes TEXT
);

CREATE TABLE IF NOT EXISTS site_metadata (
    site_id INTEGER NOT NULL,
    key TEXT NOT NULL,
    value TEXT,
    PRIMARY KEY (site_id, key),
    FOREIGN KEY (site_id) REFERENCES sites(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS backups (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    site_id INTEGER NOT NULL,
    backup_path TEXT NOT NULL,
    backup_type TEXT NOT NULL,
    size_bytes INTEGER,
    status TEXT DEFAULT 'completed',
    created_at TEXT NOT NULL,
    FOREIGN KEY (site_id) REFERENCES sites(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS audit_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    action TEXT NOT NULL,
    site_id INTEGER,
    user TEXT,
    details TEXT,
    timestamp TEXT NOT NULL,
    FOREIGN KEY (site_id) REFERENCES sites(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_sites_domain ON sites(domain);
CREATE INDEX IF NOT EXISTS idx_sites_status ON sites(status);
CREATE INDEX IF NOT EXISTS idx_backups_site_id ON backups(site_id);
CREATE INDEX IF NOT EXISTS idx_audit_site_id ON audit_log(site_id);
EOF
        
        chmod 600 "$db_path"
        log::success "Database created successfully"
    else
        # Check and migrate schema if needed
        db::migrate || return 1
    fi
    
    return 0
}

# Migrate database schema
function db::migrate() {
    local db_path="${WM_DB_PATH}"
    
    log::debug "Checking database schema..."
    
    # Check if metadata table exists, create if not
    if ! sqlite3 "$db_path" "SELECT name FROM sqlite_master WHERE type='table' AND name='site_metadata';" | grep -q "site_metadata"; then
        log::info "Adding site_metadata table..."
        sqlite3 "$db_path" <<'EOF' || return 1
CREATE TABLE site_metadata (
    site_id INTEGER NOT NULL,
    key TEXT NOT NULL,
    value TEXT,
    PRIMARY KEY (site_id, key),
    FOREIGN KEY (site_id) REFERENCES sites(id) ON DELETE CASCADE
);
EOF
    fi
    
    # Add columns if missing
    local columns=("status:TEXT DEFAULT 'active'" "linux_user:TEXT" "updated_at:TEXT" "created_by:TEXT" "notes:TEXT")
    
    for col_def in "${columns[@]}"; do
        local col_name="${col_def%%:*}"
        local col_type="${col_def#*:}"
        
        if ! sqlite3 "$db_path" "PRAGMA table_info(sites);" | grep -q "\\b${col_name}\\b"; then
            log::info "Adding column: sites.${col_name}"
            sqlite3 "$db_path" "ALTER TABLE sites ADD COLUMN ${col_name} ${col_type};" || {
                log::warn "Failed to add column: ${col_name}"
            }
        fi
    done
    
    return 0
}

# Execute SQLite query safely
function db::query() {
    local query="$1"
    local db_path="${WM_DB_PATH}"
    
    log::debug "Executing query: $query"
    
    local result
    result=$(sqlite3 "$db_path" "$query" 2>&1) || {
        log::error "Query failed: $query"
        log::error "Error: $result"
        return 1
    }
    
    echo "$result"
    return 0
}

# Insert site record
function db::insert_site() {
    local name="$1"
    local domain="$2"
    local db_name="$3"
    local db_user="$4"
    local php_version="$5"
    local linux_user="$6"
    local created_by="${7:-system}"
    
    # Sanitize inputs
    name=$(validator::sanitize_sqlite "$name")
    domain=$(validator::sanitize_sqlite "$domain")
    db_name=$(validator::sanitize_sqlite "$db_name")
    db_user=$(validator::sanitize_sqlite "$db_user")
    php_version=$(validator::sanitize_sqlite "$php_version")
    linux_user=$(validator::sanitize_sqlite "$linux_user")
    created_by=$(validator::sanitize_sqlite "$created_by")
    
    local query="INSERT INTO sites (name, domain, db_name, db_user, php_version, linux_user, status, created_at, created_by) 
                 VALUES ('${name}', '${domain}', '${db_name}', '${db_user}', '${php_version}', '${linux_user}', 'active', datetime('now'), '${created_by}');"
    
    db::query "$query" || return 1
    
    # Get last inserted ID
    db::query "SELECT last_insert_rowid();"
}

# Get site by domain
function db::get_site() {
    local domain="$1"
    domain=$(validator::sanitize_sqlite "$domain")
    
    db::query "SELECT * FROM sites WHERE domain='${domain}' AND status='active';"
}

# Get site field
function db::get_field() {
    local domain="$1"
    local field="$2"
    
    domain=$(validator::sanitize_sqlite "$domain")
    
    db::query "SELECT ${field} FROM sites WHERE domain='${domain}' AND status='active';"
}

# Update site record
function db::update_site() {
    local domain="$1"
    local field="$2"
    local value="$3"
    
    domain=$(validator::sanitize_sqlite "$domain")
    value=$(validator::sanitize_sqlite "$value")
    
    # Validate field name (whitelist approach)
    local allowed_fields=("name" "db_name" "db_user" "php_version" "status" "linux_user" "notes")
    
    if ! validator::in_list "$field" "${allowed_fields[@]}"; then
        log::error "Invalid field name: $field"
        return 1
    fi
    
    db::query "UPDATE sites SET ${field}='${value}', updated_at=datetime('now') WHERE domain='${domain}';"
}

# Delete site (soft delete)
function db::delete_site() {
    local domain="$1"
    domain=$(validator::sanitize_sqlite "$domain")
    
    db::query "UPDATE sites SET status='deleted', updated_at=datetime('now') WHERE domain='${domain}';"
}

# Permanently delete site
function db::purge_site() {
    local domain="$1"
    domain=$(validator::sanitize_sqlite "$domain")
    
    db::query "DELETE FROM sites WHERE domain='${domain}';"
}

# List all active sites
function db::list_sites() {
    local format="${1:-table}"
    
    if [[ "$format" == "json" ]]; then
        db::query "SELECT json_group_array(json_object('id', id, 'name', name, 'domain', domain, 'php_version', php_version, 'created_at', created_at)) FROM sites WHERE status='active';"
    else
        db::query "SELECT id, name, domain, php_version, created_at FROM sites WHERE status='active' ORDER BY created_at DESC;"
    fi
}

# Check if site exists
function db::site_exists() {
    local domain="$1"
    domain=$(validator::sanitize_sqlite "$domain")
    
    local count
    count=$(db::query "SELECT COUNT(*) FROM sites WHERE domain='${domain}' AND status='active';")
    
    [[ "$count" -gt 0 ]]
}

# Get site count
function db::get_site_count() {
    db::query "SELECT COUNT(*) FROM sites WHERE status='active';"
}

# Add metadata
function db::add_metadata() {
    local site_id="$1"
    local key="$2"
    local value="$3"
    
    key=$(validator::sanitize_sqlite "$key")
    value=$(validator::sanitize_sqlite "$value")
    
    db::query "INSERT OR REPLACE INTO site_metadata (site_id, key, value) VALUES (${site_id}, '${key}', '${value}');"
}

# Get metadata
function db::get_metadata() {
    local site_id="$1"
    local key="$2"
    
    key=$(validator::sanitize_sqlite "$key")
    
    db::query "SELECT value FROM site_metadata WHERE site_id=${site_id} AND key='${key}';"
}

# Log backup
function db::log_backup() {
    local site_id="$1"
    local backup_path="$2"
    local backup_type="$3"
    local size_bytes="$4"
    
    backup_path=$(validator::sanitize_sqlite "$backup_path")
    backup_type=$(validator::sanitize_sqlite "$backup_type")
    
    db::query "INSERT INTO backups (site_id, backup_path, backup_type, size_bytes, created_at) VALUES (${site_id}, '${backup_path}', '${backup_type}', ${size_bytes}, datetime('now'));"
}

# Get backups for site
function db::get_backups() {
    local domain="$1"
    domain=$(validator::sanitize_sqlite "$domain")
    
    db::query "SELECT b.* FROM backups b JOIN sites s ON b.site_id = s.id WHERE s.domain='${domain}' ORDER BY b.created_at DESC;"
}

# Audit log
function db::audit() {
    local action="$1"
    local site_id="${2:-NULL}"
    local user="${3:-system}"
    local details="${4:-}"
    
    action=$(validator::sanitize_sqlite "$action")
    user=$(validator::sanitize_sqlite "$user")
    details=$(validator::sanitize_sqlite "$details")
    
    if [[ "$site_id" == "NULL" ]]; then
        db::query "INSERT INTO audit_log (action, user, details, timestamp) VALUES ('${action}', '${user}', '${details}', datetime('now'));"
    else
        db::query "INSERT INTO audit_log (action, site_id, user, details, timestamp) VALUES ('${action}', ${site_id}, '${user}', '${details}', datetime('now'));"
    fi
}

# Get audit log
function db::get_audit_log() {
    local limit="${1:-50}"
    
    db::query "SELECT * FROM audit_log ORDER BY timestamp DESC LIMIT ${limit};"
}

# Database backup
function db::backup() {
    local backup_dir="${WM_BACKUP_PATH}/database"
    local timestamp
    timestamp=$(date '+%Y%m%d_%H%M%S')
    local backup_file="${backup_dir}/sites_${timestamp}.db"
    
    mkdir -p "$backup_dir" || {
        log::error "Failed to create backup directory"
        return 1
    }
    
    log::info "Backing up database to: $backup_file"
    
    cp "${WM_DB_PATH}" "$backup_file" || {
        log::error "Database backup failed"
        return 1
    }
    
    gzip "$backup_file" || {
        log::warn "Failed to compress backup"
    }
    
    log::success "Database backed up: ${backup_file}.gz"
    
    # Clean old backups
    find "$backup_dir" -name "sites_*.db.gz" -mtime +${WM_BACKUP_RETENTION_DAYS:-30} -delete 2>/dev/null
    
    return 0
}

# Database integrity check
function db::check() {
    log::info "Checking database integrity..."
    
    local result
    result=$(db::query "PRAGMA integrity_check;")
    
    if [[ "$result" == "ok" ]]; then
        log::success "Database integrity check passed"
        return 0
    else
        log::error "Database integrity check failed: $result"
        return 1
    fi
}

# Optimize database
function db::optimize() {
    log::info "Optimizing database..."
    
    db::query "VACUUM;" || {
        log::error "Database optimization failed"
        return 1
    }
    
    log::success "Database optimized"
    return 0
}
