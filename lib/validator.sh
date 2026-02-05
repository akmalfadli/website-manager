#!/bin/bash
# lib/validator.sh - Input validation library

# Load logger if not loaded
[[ -z "${LOG_LEVEL_INFO:-}" ]] && source "$(dirname "${BASH_SOURCE[0]}")/logger.sh"

# Validate domain name (RFC 1035)
function validator::domain() {
    local domain="$1"
    
    # Check length
    if [[ ${#domain} -eq 0 ]]; then
        log::error "Domain cannot be empty"
        return 1
    fi
    
    if [[ ${#domain} -gt 253 ]]; then
        log::error "Domain too long (max 253 characters): $domain"
        return 1
    fi
    
    # RFC compliant pattern
    local pattern='^([a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?\.)*[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?$'
    
    if [[ ! "$domain" =~ $pattern ]]; then
        log::error "Invalid domain format: $domain"
        return 1
    fi
    
    # Check for path traversal attempts
    if [[ "$domain" =~ \.\. ]] || [[ "$domain" =~ / ]] || [[ "$domain" =~ \\ ]]; then
        log::error "Domain contains invalid characters: $domain"
        return 1
    fi
    
    # Check for common injection patterns
    if [[ "$domain" =~ [\;\&\|\$\`] ]]; then
        log::error "Domain contains shell metacharacters: $domain"
        return 1
    fi
    
    log::debug "Domain validated: $domain"
    return 0
}

# Validate database name
function validator::db_name() {
    local db_name="$1"
    
    # MySQL database name rules
    if [[ ! "$db_name" =~ ^[a-zA-Z0-9_]+$ ]]; then
        log::error "Database name must contain only alphanumeric and underscore: $db_name"
        return 1
    fi
    
    if [[ ${#db_name} -gt 64 ]]; then
        log::error "Database name too long (max 64 characters): $db_name"
        return 1
    fi
    
    if [[ ${#db_name} -lt 3 ]]; then
        log::error "Database name too short (min 3 characters): $db_name"
        return 1
    fi
    
    # Check reserved words
    local reserved_words=("information_schema" "mysql" "performance_schema" "sys" "test")
    for word in "${reserved_words[@]}"; do
        if [[ "${db_name,,}" == "$word" ]]; then
            log::error "Database name is reserved: $db_name"
            return 1
        fi
    done
    
    log::debug "Database name validated: $db_name"
    return 0
}

# Validate username (Linux/MySQL compatible)
function validator::username() {
    local username="$1"
    
    # Linux username rules
    if [[ ! "$username" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
        log::error "Username must start with lowercase letter or underscore: $username"
        return 1
    fi
    
    if [[ ${#username} -gt 32 ]]; then
        log::error "Username too long (max 32 characters): $username"
        return 1
    fi
    
    if [[ ${#username} -lt 3 ]]; then
        log::error "Username too short (min 3 characters): $username"
        return 1
    fi
    
    # Check reserved usernames
    local reserved=("root" "admin" "administrator" "www-data" "mysql" "nobody")
    for word in "${reserved[@]}"; do
        if [[ "${username,,}" == "$word" ]]; then
            log::error "Username is reserved: $username"
            return 1
        fi
    done
    
    log::debug "Username validated: $username"
    return 0
}

# Validate password strength
function validator::password() {
    local password="$1"
    local min_length="${WM_MIN_PASSWORD_LENGTH:-12}"
    
    if [[ ${#password} -lt $min_length ]]; then
        log::error "Password too short (min $min_length characters)"
        return 1
    fi
    
    if [[ "${WM_ENFORCE_STRONG_PASSWORDS:-true}" == "true" ]]; then
        # Check for uppercase
        if [[ ! "$password" =~ [A-Z] ]]; then
            log::error "Password must contain at least one uppercase letter"
            return 1
        fi
        
        # Check for lowercase
        if [[ ! "$password" =~ [a-z] ]]; then
            log::error "Password must contain at least one lowercase letter"
            return 1
        fi
        
        # Check for digit
        if [[ ! "$password" =~ [0-9] ]]; then
            log::error "Password must contain at least one digit"
            return 1
        fi
        
        # Check for special character
        if [[ ! "$password" =~ [^a-zA-Z0-9] ]]; then
            log::error "Password must contain at least one special character"
            return 1
        fi
    fi
    
    log::debug "Password validated (length: ${#password})"
    return 0
}

# Validate email address
function validator::email() {
    local email="$1"
    
    local pattern='^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    
    if [[ ! "$email" =~ $pattern ]]; then
        log::error "Invalid email format: $email"
        return 1
    fi
    
    if [[ ${#email} -gt 254 ]]; then
        log::error "Email too long (max 254 characters): $email"
        return 1
    fi
    
    log::debug "Email validated: $email"
    return 0
}

# Validate absolute path
function validator::path() {
    local path="$1"
    
    # Must be absolute path
    if [[ "$path" != /* ]]; then
        log::error "Path must be absolute: $path"
        return 1
    fi
    
    # Check for path traversal
    if [[ "$path" =~ \.\. ]]; then
        log::error "Path contains traversal sequence: $path"
        return 1
    fi
    
    # Check for null bytes
    if [[ "$path" =~ $'\0' ]]; then
        log::error "Path contains null bytes: $path"
        return 1
    fi
    
    log::debug "Path validated: $path"
    return 0
}

# Validate PHP version format
function validator::php_version() {
    local version="$1"
    
    if [[ ! "$version" =~ ^[0-9]+\.[0-9]+$ ]]; then
        log::error "Invalid PHP version format (expected X.Y): $version"
        return 1
    fi
    
    # Extract major and minor
    local major="${version%%.*}"
    local minor="${version##*.}"
    
    if [[ $major -lt 7 ]] || [[ $major -gt 9 ]]; then
        log::error "Unsupported PHP major version: $major"
        return 1
    fi
    
    log::debug "PHP version validated: $version"
    return 0
}

# Validate IP address
function validator::ip() {
    local ip="$1"
    
    # IPv4 pattern
    local pattern='^([0-9]{1,3}\.){3}[0-9]{1,3}$'
    
    if [[ ! "$ip" =~ $pattern ]]; then
        log::error "Invalid IP address format: $ip"
        return 1
    fi
    
    # Validate octets
    IFS='.' read -ra OCTETS <<< "$ip"
    for octet in "${OCTETS[@]}"; do
        if [[ $octet -gt 255 ]]; then
            log::error "Invalid IP octet (>255): $octet"
            return 1
        fi
    done
    
    log::debug "IP address validated: $ip"
    return 0
}

# Validate port number
function validator::port() {
    local port="$1"
    
    if [[ ! "$port" =~ ^[0-9]+$ ]]; then
        log::error "Port must be numeric: $port"
        return 1
    fi
    
    if [[ $port -lt 1 ]] || [[ $port -gt 65535 ]]; then
        log::error "Port out of range (1-65535): $port"
        return 1
    fi
    
    log::debug "Port validated: $port"
    return 0
}

# Validate site name (for display purposes)
function validator::site_name() {
    local name="$1"
    
    if [[ ${#name} -eq 0 ]]; then
        log::error "Site name cannot be empty"
        return 1
    fi
    
    if [[ ${#name} -gt 100 ]]; then
        log::error "Site name too long (max 100 characters): $name"
        return 1
    fi
    
    # Allow alphanumeric, spaces, hyphens, underscores
    if [[ ! "$name" =~ ^[a-zA-Z0-9\ _-]+$ ]]; then
        log::error "Site name contains invalid characters: $name"
        return 1
    fi
    
    log::debug "Site name validated: $name"
    return 0
}

# Sanitize string for SQLite (escape single quotes)
function validator::sanitize_sqlite() {
    local input="$1"
    echo "${input//\'/\'\'}"
}

# Sanitize string for MySQL identifier (backtick escape)
function validator::sanitize_mysql_identifier() {
    local input="$1"
    # Remove backticks and escape
    input="${input//\`/}"
    echo "$input"
}

# Check if value is in allowed list
function validator::in_list() {
    local value="$1"
    shift
    local allowed=("$@")
    
    for item in "${allowed[@]}"; do
        if [[ "$value" == "$item" ]]; then
            return 0
        fi
    done
    
    log::error "Value '$value' not in allowed list: ${allowed[*]}"
    return 1
}

# Validate disk space availability
function validator::disk_space() {
    local path="$1"
    local required_mb="${2:-1000}"
    
    if [[ ! -d "$path" ]]; then
        log::error "Path does not exist: $path"
        return 1
    fi
    
    local available
    # macOS and Linux compatible
    available=$(df -m "$path" 2>/dev/null | awk 'NR==2 {print $4}' || echo 0)
    
    if [[ $available -lt $required_mb ]]; then
        log::error "Insufficient disk space at $path. Required: ${required_mb}MB, Available: ${available}MB"
        return 1
    fi
    
    log::debug "Disk space check passed: ${available}MB available at $path"
    return 0
}

# Validate file exists and is readable
function validator::file_readable() {
    local file="$1"
    
    if [[ ! -f "$file" ]]; then
        log::error "File does not exist: $file"
        return 1
    fi
    
    if [[ ! -r "$file" ]]; then
        log::error "File is not readable: $file"
        return 1
    fi
    
    log::debug "File validated: $file"
    return 0
}

# Validate directory exists and is writable
function validator::dir_writable() {
    local dir="$1"
    
    if [[ ! -d "$dir" ]]; then
        log::error "Directory does not exist: $dir"
        return 1
    fi
    
    if [[ ! -w "$dir" ]]; then
        log::error "Directory is not writable: $dir"
        return 1
    fi
    
    log::debug "Directory validated: $dir"
    return 0
}
