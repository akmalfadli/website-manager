#!/bin/bash
# lib/mysql.sh - MySQL operations library

LIB_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$LIB_DIR/logger.sh"
source "$LIB_DIR/validator.sh"

# Execute MySQL query safely
function mysql::exec() {
    local query="$1"
    local user="${2:-root}"
    local password="${3:-}"
    
    log::debug "Executing MySQL query (user: $user)"
    
    local temp_cnf
    temp_cnf=$(mktemp)
    chmod 600 "$temp_cnf"
    
    cat > "$temp_cnf" <<EOF
[client]
user=${user}
EOF
    
    if [[ -n "$password" ]]; then
        echo "password=${password}" >> "$temp_cnf"
    fi
    
    local result
    local exit_code
    
    result=$(mysql --defaults-extra-file="$temp_cnf" -e "$query" 2>&1)
    exit_code=$?
    
    rm -f "$temp_cnf"
    
    if [[ $exit_code -ne 0 ]]; then
        log::error "MySQL query failed: $result"
        return 1
    fi
    
    echo "$result"
    return 0
}

# Create database
function mysql::create_database() {
    local db_name="$1"
    
    validator::db_name "$db_name" || return 1
    
    # Sanitize for MySQL
    db_name=$(validator::sanitize_mysql_identifier "$db_name")
    
    log::info "Creating MySQL database: $db_name"
    
    mysql::exec "CREATE DATABASE IF NOT EXISTS \`${db_name}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" || {
        log::error "Failed to create database: $db_name"
        return 1
    }
    
    log::success "Database created: $db_name"
    return 0
}

# Create database user
function mysql::create_user() {
    local db_user="$1"
    local db_password="$2"
    local db_name="$3"
    
    validator::username "$db_user" || return 1
    validator::password "$db_password" || return 1
    validator::db_name "$db_name" || return 1
    
    log::info "Creating MySQL user: $db_user"
    
    # Create user with secure password
    local temp_sql
    temp_sql=$(mktemp)
    chmod 600 "$temp_sql"
    
    cat > "$temp_sql" <<EOF
CREATE USER IF NOT EXISTS '${db_user}'@'localhost' IDENTIFIED BY '${db_password}';
GRANT ALL PRIVILEGES ON \`${db_name}\`.* TO '${db_user}'@'localhost';
FLUSH PRIVILEGES;
EOF
    
    if mysql < "$temp_sql" 2>&1; then
        rm -f "$temp_sql"
        log::success "User created and privileges granted: $db_user"
        return 0
    else
        rm -f "$temp_sql"
        log::error "Failed to create user: $db_user"
        return 1
    fi
}

# Drop database
function mysql::drop_database() {
    local db_name="$1"
    
    validator::db_name "$db_name" || return 1
    
    log::warn "Dropping MySQL database: $db_name"
    
    mysql::exec "DROP DATABASE IF EXISTS \`${db_name}\`;" || {
        log::error "Failed to drop database: $db_name"
        return 1
    }
    
    log::success "Database dropped: $db_name"
    return 0
}

# Drop user
function mysql::drop_user() {
    local db_user="$1"
    
    validator::username "$db_user" || return 1
    
    log::warn "Dropping MySQL user: $db_user"
    
    mysql::exec "DROP USER IF EXISTS '${db_user}'@'localhost';" || {
        log::error "Failed to drop user: $db_user"
        return 1
    }
    
    log::success "User dropped: $db_user"
    return 0
}

# Check if database exists
function mysql::database_exists() {
    local db_name="$1"
    
    local result
    result=$(mysql::exec "SHOW DATABASES LIKE '${db_name}';")
    
    [[ -n "$result" ]]
}

# Check if user exists
function mysql::user_exists() {
    local db_user="$1"
    
    local result
    result=$(mysql::exec "SELECT User FROM mysql.user WHERE User='${db_user}' AND Host='localhost';")
    
    [[ -n "$result" ]] && [[ "$result" != "User" ]]
}

# Get database size
function mysql::get_database_size() {
    local db_name="$1"
    
    mysql::exec "SELECT ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS 'Size_MB' FROM information_schema.TABLES WHERE table_schema = '${db_name}';" | tail -n 1
}

# Backup database
function mysql::backup_database() {
    local db_name="$1"
    local db_user="$2"
    local db_password="$3"
    local backup_file="$4"
    
    validator::db_name "$db_name" || return 1
    
    log::info "Backing up database: $db_name"
    
    local temp_cnf
    temp_cnf=$(mktemp)
    chmod 600 "$temp_cnf"
    
    cat > "$temp_cnf" <<EOF
[mysqldump]
user=${db_user}
password=${db_password}
EOF
    
    if mysqldump --defaults-extra-file="$temp_cnf" \
        --single-transaction \
        --routines \
        --triggers \
        --events \
        --quick \
        --lock-tables=false \
        "${db_name}" > "$backup_file" 2>&1; then
        
        rm -f "$temp_cnf"
        log::success "Database backed up: $backup_file"
        return 0
    else
        rm -f "$temp_cnf"
        log::error "Database backup failed: $db_name"
        return 1
    fi
}

# Import database
function mysql::import_database() {
    local db_name="$1"
    local db_user="$2"
    local db_password="$3"
    local sql_file="$4"
    
    validator::db_name "$db_name" || return 1
    validator::file_readable "$sql_file" || return 1
    
    log::info "Importing database: $db_name from $sql_file"
    
    local temp_cnf
    temp_cnf=$(mktemp)
    chmod 600 "$temp_cnf"
    
    cat > "$temp_cnf" <<EOF
[client]
user=${db_user}
password=${db_password}
EOF
    
    if mysql --defaults-extra-file="$temp_cnf" "${db_name}" < "$sql_file" 2>&1; then
        rm -f "$temp_cnf"
        log::success "Database imported: $db_name"
        return 0
    else
        rm -f "$temp_cnf"
        log::error "Database import failed: $db_name"
        return 1
    fi
}

# Remove DEFINER from SQL dump
function mysql::remove_definer() {
    local sql_file="$1"
    
    validator::file_readable "$sql_file" || return 1
    
    log::info "Removing DEFINER statements from: $sql_file"
    
    # Create backup
    cp "$sql_file" "${sql_file}.bak" || {
        log::error "Failed to create backup"
        return 1
    }
    
    # Remove DEFINER using multiple patterns
    sed -i.tmp \
        -e 's/DEFINER[ ]*=[ ]*`[^`]*`@`[^`]*`//g' \
        -e 's/DEFINER[ ]*=[ ]*[^*]*\*\///g' \
        "$sql_file" || {
        log::error "Failed to remove DEFINER"
        mv "${sql_file}.bak" "$sql_file"
        return 1
    }
    
    rm -f "${sql_file}.tmp" "${sql_file}.bak"
    log::success "DEFINER statements removed"
    return 0
}

# Test MySQL connection
function mysql::test_connection() {
    log::info "Testing MySQL connection..."
    
    if mysql::exec "SELECT 1;" >/dev/null 2>&1; then
        log::success "MySQL connection successful"
        return 0
    else
        log::error "MySQL connection failed"
        return 1
    fi
}

# Get MySQL version
function mysql::get_version() {
    mysql::exec "SELECT VERSION();" | tail -n 1
}

# Optimize database
function mysql::optimize_database() {
    local db_name="$1"
    
    validator::db_name "$db_name" || return 1
    
    log::info "Optimizing database: $db_name"
    
    local tables
    tables=$(mysql::exec "SELECT table_name FROM information_schema.tables WHERE table_schema='${db_name}';" | tail -n +2)
    
    for table in $tables; do
        mysql::exec "OPTIMIZE TABLE \`${db_name}\`.\`${table}\`;" >/dev/null 2>&1 || {
            log::warn "Failed to optimize table: $table"
        }
    done
    
    log::success "Database optimized: $db_name"
    return 0
}
