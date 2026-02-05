#!/bin/bash
# install.sh - Website Manager Installation Script
# Version: 4.0.0

set -euo pipefail

INSTALL_DIR="/opt/website-manager"
BIN_LINK="/usr/local/bin/website-manager"
CONFIG_DIR="/etc/website-manager"
CONFIG_FILE="${CONFIG_DIR}/config.env"
LOG_DIR="/var/log/website-manager"
BACKUP_DIR="/var/www/backups"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

function log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

function log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

function log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

function check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        echo "Please run: sudo $0"
        exit 1
    fi
}

function check_os() {
    if [[ ! -f /etc/os-release ]]; then
        log_error "Cannot detect operating system"
        exit 1
    fi
    
    source /etc/os-release
    
    if [[ "$ID" != "ubuntu" ]] && [[ "$ID" != "debian" ]]; then
        log_warn "This script is tested on Ubuntu/Debian only"
        read -p "Continue anyway? (y/n): " continue
        if [[ "$continue" != "y" ]]; then
            exit 1
        fi
    fi
    
    log_info "Detected OS: $PRETTY_NAME"
}

function check_dependencies() {
    log_info "Checking dependencies..."
    
    local deps=("nginx" "mysql" "sqlite3" "certbot" "rsync")
    local missing=()
    
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        log_warn "Missing dependencies: ${missing[*]}"
        echo ""
        echo "Install with:"
        echo "  apt update"
        echo "  apt install -y nginx mysql-server sqlite3 certbot python3-certbot-nginx rsync"
        echo ""
        read -p "Install missing dependencies now? (y/n): " install
        
        if [[ "$install" == "y" ]]; then
            apt update
            apt install -y "${missing[@]}"
        else
            log_error "Required dependencies not installed"
            exit 1
        fi
    fi
    
    log_info "All dependencies satisfied"
}

function check_php() {
    log_info "Checking PHP installations..."
    
    local php_versions=()
    
    for socket in /run/php/php*-fpm.sock; do
        if [[ -S "$socket" ]]; then
            local version
            version=$(basename "$socket" | sed -n 's/php\([0-9]\+\.[0-9]\+\)-fpm.sock/\1/p')
            if [[ -n "$version" ]]; then
                php_versions+=("$version")
            fi
        fi
    done
    
    if [[ ${#php_versions[@]} -eq 0 ]]; then
        log_warn "No PHP-FPM installations found"
        echo ""
        echo "Install PHP-FPM with:"
        echo "  apt install -y php8.2-fpm php8.2-mysql php8.2-cli php8.2-common php8.2-mbstring php8.2-xml"
        echo ""
        read -p "Continue installation anyway? (y/n): " continue
        if [[ "$continue" != "y" ]]; then
            exit 1
        fi
    else
        log_info "Found PHP versions: ${php_versions[*]}"
    fi
}

function create_directories() {
    log_info "Creating directories..."
    
    mkdir -p "$INSTALL_DIR" "$CONFIG_DIR" "$LOG_DIR" "$BACKUP_DIR"
    mkdir -p /var/www/sites
    
    chmod 755 "$INSTALL_DIR"
    chmod 700 "$CONFIG_DIR"
    chmod 755 "$LOG_DIR"
    chmod 755 "$BACKUP_DIR"
    
    log_info "Directories created"
}

function install_files() {
    log_info "Installing application files..."
    
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    
    # Copy files
    cp -r "${script_dir}/lib" "$INSTALL_DIR/"
    cp -r "${script_dir}/bin" "$INSTALL_DIR/"
    cp "${script_dir}/config/config.env.example" "${CONFIG_DIR}/"
    
    # Make executable
    chmod +x "${INSTALL_DIR}/bin/website-manager"
    
    # Create symlink
    ln -sf "${INSTALL_DIR}/bin/website-manager" "$BIN_LINK"
    
    log_info "Files installed"
}

function create_config() {
    if [[ -f "$CONFIG_FILE" ]]; then
        log_warn "Configuration file already exists: $CONFIG_FILE"
        read -p "Overwrite? (y/n): " overwrite
        if [[ "$overwrite" != "y" ]]; then
            log_info "Keeping existing configuration"
            return 0
        fi
    fi
    
    log_info "Creating configuration file..."
    
    cp "${CONFIG_DIR}/config.env.example" "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
    
    # Auto-detect default PHP version
    local default_php=""
    for socket in /run/php/php*-fpm.sock; do
        if [[ -S "$socket" ]]; then
            default_php=$(basename "$socket" | sed -n 's/php\([0-9]\+\.[0-9]\+\)-fpm.sock/\1/p')
            break
        fi
    done
    
    if [[ -n "$default_php" ]]; then
        sed -i "s/export WM_PHP_DEFAULT_VERSION=.*/export WM_PHP_DEFAULT_VERSION=\"${default_php}\"/" "$CONFIG_FILE"
    fi
    
    log_info "Configuration file created: $CONFIG_FILE"
    log_warn "Please edit $CONFIG_FILE to customize settings"
}

function setup_logrotate() {
    log_info "Setting up log rotation..."
    
    cat > /etc/logrotate.d/website-manager <<'EOF'
/var/log/website-manager/*.log {
    daily
    rotate 30
    compress
    delaycompress
    notifempty
    create 640 root root
    sharedscripts
    postrotate
        systemctl reload rsyslog > /dev/null 2>&1 || true
    endscript
}
EOF
    
    log_info "Log rotation configured"
}

function setup_cron() {
    log_info "Setting up cron jobs..."
    
    # SSL renewal (weekly)
    if ! crontab -l 2>/dev/null | grep -q "website-manager ssl-renew"; then
        (crontab -l 2>/dev/null || true; echo "0 3 * * 0 /usr/local/bin/website-manager ssl-renew all >> /var/log/website-manager/cron.log 2>&1") | crontab -
        log_info "Added SSL renewal cron job (weekly at 3 AM)"
    fi
    
    # Database backup (daily)
    if ! crontab -l 2>/dev/null | grep -q "website-manager db-backup"; then
        (crontab -l 2>/dev/null || true; echo "0 2 * * * /usr/local/bin/website-manager db-backup >> /var/log/website-manager/cron.log 2>&1") | crontab -
        log_info "Added database backup cron job (daily at 2 AM)"
    fi
}

function run_tests() {
    log_info "Running basic tests..."
    
    # Test MySQL connection
    if mysql -e "SELECT 1;" >/dev/null 2>&1; then
        log_info "✓ MySQL connection successful"
    else
        log_warn "✗ MySQL connection failed"
    fi
    
    # Test Nginx
    if nginx -t >/dev/null 2>&1; then
        log_info "✓ Nginx configuration valid"
    else
        log_warn "✗ Nginx configuration invalid"
    fi
    
    # Test CLI
    if website-manager version >/dev/null 2>&1; then
        log_info "✓ CLI command working"
    else
        log_warn "✗ CLI command failed"
    fi
}

function show_next_steps() {
    echo ""
    echo "=========================================="
    echo "  Website Manager Installed Successfully"
    echo "=========================================="
    echo ""
    echo "Next steps:"
    echo ""
    echo "1. Edit configuration:"
    echo "   nano $CONFIG_FILE"
    echo ""
    echo "2. Create your first website:"
    echo "   website-manager create"
    echo ""
    echo "3. List all websites:"
    echo "   website-manager list"
    echo ""
    echo "4. View help:"
    echo "   website-manager help"
    echo ""
    echo "Log files: $LOG_DIR"
    echo "Database:  /var/www/sites.db"
    echo "Sites:     /var/www/sites/"
    echo ""
    echo "=========================================="
}

# Main installation flow
function main() {
    echo ""
    echo "=========================================="
    echo "  Website Manager Installation"
    echo "  Version: 4.0.0"
    echo "=========================================="
    echo ""
    
    check_root
    check_os
    check_dependencies
    check_php
    create_directories
    install_files
    create_config
    setup_logrotate
    setup_cron
    run_tests
    show_next_steps
    
    echo ""
}

main "$@"
