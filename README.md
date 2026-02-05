# Website Manager v4.0.0

Production-ready, enterprise-grade website management tool for Linux servers.

## 🚀 Features

### Core Features

- ✅ **Multi-site Management** - Manage unlimited websites on a single server
- ✅ **PHP Version Control** - Support for multiple PHP versions with easy switching
- ✅ **Automated SSL** - Automatic SSL certificate installation and renewal
- ✅ **Database Management** - Automated MySQL database and user creation
- ✅ **Nginx Configuration** - Optimized configurations for Laravel, WordPress, and more
- ✅ **User Isolation** - Each site runs under its own Linux user for security
- ✅ **Comprehensive Logging** - Full audit trail of all operations

### Security Features

- 🔒 **Input Validation** - All user inputs are validated and sanitized
- 🔒 **SQL Injection Protection** - Parameterized queries and escaping
- 🔒 **Command Injection Protection** - Proper quoting and validation
- 🔒 **Secure Password Handling** - No passwords in process lists or logs
- 🔒 **File Permissions** - Restrictive permissions with user isolation
- 🔒 **PHP Security** - Disabled dangerous functions and restricted open_basedir
- 🔒 **Rollback Support** - Automatic rollback on failures

### Operations Features

- 📊 **Audit Logging** - Track all changes and operations
- 📈 **Monitoring Ready** - Structured logs for easy monitoring
- 🔄 **Automatic Backups** - Scheduled database and file backups
- 🔧 **Easy Recovery** - Soft delete with trash recovery
- 📱 **Notifications** - Optional Telegram and email notifications

## 📋 Requirements

### Operating System

- Ubuntu 20.04 LTS or later (recommended)
- Debian 10 or later
- Other Linux distributions (untested)

### Software Dependencies

- **Nginx** - Web server
- **MySQL** 5.7+ or MariaDB 10.3+ - Database server
- **PHP-FPM** 7.4+ - PHP processor (8.2 recommended)
- **SQLite** 3.x - Application database
- **Certbot** - SSL certificate management
- **rsync** - File synchronization

### System Requirements

- **CPU**: 2+ cores recommended
- **RAM**: 2GB+ recommended
- **Disk**: 10GB+ free space
- **Root Access**: Required for installation

## 🔧 Installation

### Quick Install

```bash
# Clone repository
git clone https://github.com/akmalfadli/website-manager/website-manager.git
cd website-manager

# Run installer
sudo ./install.sh
```

### Manual Installation

```bash
# Install dependencies
sudo apt update
sudo apt install -y nginx mysql-server sqlite3 certbot python3-certbot-nginx rsync
sudo apt install -y php8.2-fpm php8.2-mysql php8.2-cli php8.2-common php8.2-mbstring php8.2-xml

# Create directories
sudo mkdir -p /opt/website-manager /etc/website-manager /var/log/website-manager

# Copy files
sudo cp -r lib bin /opt/website-manager/
sudo cp config/config.env.example /etc/website-manager/config.env

# Create symlink
sudo ln -s /opt/website-manager/bin/website-manager /usr/local/bin/website-manager

# Set permissions
sudo chmod +x /opt/website-manager/bin/website-manager
sudo chmod 600 /etc/website-manager/config.env
```

### Post-Installation

1. **Edit configuration:**

   ```bash
   sudo nano /etc/website-manager/config.env
   ```

2. **Configure MySQL:**

   ```bash
   sudo mysql_secure_installation
   ```

3. **Test installation:**
   ```bash
   website-manager version
   ```

## 📖 Usage

### Create a New Website

```bash
sudo website-manager create
```

Follow the interactive prompts to:

1. Enter website name
2. Enter domain name
3. Configure database
4. Select PHP version
5. Choose site type (Laravel, WordPress, Static, Generic)
6. Configure SSL certificate

### List All Websites

```bash
sudo website-manager list
```

### View Website Information

```bash
sudo website-manager info example.com
```

### Delete a Website

```bash
sudo website-manager delete example.com
```

### SSL Certificate Management

```bash
# Renew single site
sudo website-manager ssl-renew example.com

# Renew all sites
sudo website-manager ssl-renew all

# Check SSL status
sudo website-manager ssl-status example.com
```

### Change PHP Version

```bash
sudo website-manager php-change
```

### Database Operations

```bash
# Backup database
sudo website-manager db-backup

# Check database integrity
sudo website-manager db-check
```

### View Logs

```bash
# View last 50 log entries
sudo website-manager logs

# View last 100 entries
sudo website-manager logs 100

# View audit log
sudo website-manager audit
```

## 🗂️ Directory Structure

```
/opt/website-manager/          # Application installation
├── bin/
│   └── website-manager        # Main executable
└── lib/
    ├── logger.sh              # Logging library
    ├── validator.sh           # Input validation
    ├── database.sh            # SQLite operations
    ├── mysql.sh               # MySQL operations
    ├── php.sh                 # PHP-FPM management
    ├── nginx.sh               # Nginx configuration
    └── site.sh                # Site operations

/etc/website-manager/          # Configuration
└── config.env                 # Main configuration file

/var/log/website-manager/      # Application logs
├── app.log                    # Main application log
└── cron.log                   # Cron job logs

/var/www/sites/                # Website files
└── example.com/
    ├── public/                # Web root
    ├── storage/               # Writable storage
    ├── tmp/                   # PHP temp files
    └── sessions/              # PHP sessions

/var/www/backups/              # Backups
├── database/                  # Database backups
└── trash/                     # Deleted sites (soft delete)
```

## ⚙️ Configuration

### Main Configuration File

Edit `/etc/website-manager/config.env`:

```bash
# PHP Settings
export WM_PHP_DEFAULT_VERSION="8.2"
export WM_PHP_MEMORY_LIMIT="256M"
export WM_PHP_MAX_EXECUTION_TIME="300"
export WM_PHP_UPLOAD_MAX_SIZE="50M"

# Limits and Quotas
export WM_MAX_SITES="100"
export WM_MIN_DISK_SPACE_MB="1000"
export WM_BACKUP_RETENTION_DAYS="30"

# Security
export WM_MIN_PASSWORD_LENGTH="12"
export WM_ENFORCE_STRONG_PASSWORDS="true"

# Features
export WM_ENABLE_AUTO_SSL="true"
export WM_ENABLE_AUTO_BACKUP="true"

# Notifications (optional)
export WM_TELEGRAM_ENABLED="false"
export WM_TELEGRAM_TOKEN="your_bot_token"
export WM_TELEGRAM_CHAT_ID="your_chat_id"
```

### PHP Pool Configuration

Each site gets its own PHP-FPM pool with:

- Dedicated socket
- Process isolation
- Resource limits
- Security restrictions
- Custom temp/session directories

### Nginx Configuration

Automatic configuration for:

- **Laravel**: Routes, static files, security headers
- **WordPress**: Permalinks, wp-admin protection, upload security
- **Static**: HTML/CSS/JS serving with caching
- **Generic PHP**: Basic PHP execution

## 🔒 Security Best Practices

### Application Security

1. **User Isolation**: Each site runs under its own Linux user
2. **File Permissions**: Restrictive permissions (750 directories, 640 files)
3. **PHP Restrictions**: Disabled dangerous functions, restricted open_basedir
4. **Input Validation**: All inputs validated before use
5. **SQL Protection**: Parameterized queries, no direct interpolation
6. **Password Security**: No passwords in logs or process lists

### Server Hardening

```bash
# Firewall
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable

# Fail2ban for SSH
sudo apt install fail2ban
sudo systemctl enable fail2ban

# MySQL hardening
sudo mysql_secure_installation

# Automatic security updates
sudo apt install unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades
```

### Regular Maintenance

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Check logs
sudo website-manager logs

# Check audit trail
sudo website-manager audit

# Verify database
sudo website-manager db-check

# Test backups regularly
```

## 🐛 Troubleshooting

### Common Issues

**Issue: Command not found**

```bash
# Check symlink
ls -la /usr/local/bin/website-manager

# Recreate symlink
sudo ln -sf /opt/website-manager/bin/website-manager /usr/local/bin/website-manager
```

**Issue: MySQL connection failed**

```bash
# Test MySQL
sudo mysql -e "SELECT 1;"

# Check MySQL service
sudo systemctl status mysql
```

**Issue: PHP-FPM not found**

```bash
# Install PHP-FPM
sudo apt install php8.2-fpm

# Check service
sudo systemctl status php8.2-fpm
```

**Issue: Nginx test failed**

```bash
# Test configuration
sudo nginx -t

# View error
sudo nginx -T

# Check logs
sudo tail /var/log/nginx/error.log
```

**Issue: SSL certificate failed**

```bash
# Check certbot
sudo certbot certificates

# Test in staging mode
# Edit /etc/website-manager/config.env
export WM_CERTBOT_STAGING="true"
```

### Debug Mode

Enable verbose logging:

```bash
# Edit config
sudo nano /etc/website-manager/config.env

# Set debug options
export WM_LOG_LEVEL="DEBUG"
export WM_VERBOSE="true"
export WM_DEBUG="true"

# View debug logs
sudo tail -f /var/log/website-manager/app.log
```

### Get Help

```bash
# View help
website-manager help

# Check version
website-manager version

# View configuration
cat /etc/website-manager/config.env
```

## 📊 Monitoring

### Log Monitoring

```bash
# Real-time log monitoring
sudo tail -f /var/log/website-manager/app.log

# Search logs
sudo grep "ERROR" /var/log/website-manager/app.log

# View specific site operations
sudo grep "example.com" /var/log/website-manager/app.log
```

### System Monitoring

```bash
# Check disk usage
df -h

# Check site sizes
du -sh /var/www/sites/*

# Check database sizes
sudo website-manager info <domain>

# Monitor PHP-FPM
sudo systemctl status php8.2-fpm
```

### Audit Trail

```bash
# View recent actions
sudo website-manager audit

# View specific actions
sudo sqlite3 /var/www/sites.db "SELECT * FROM audit_log WHERE action='site_created';"
```

## 🔄 Backup & Recovery

### Automated Backups

Configured via cron (installed automatically):

```bash
# Database backup: Daily at 2 AM
0 2 * * * /usr/local/bin/website-manager db-backup

# SSL renewal: Weekly at 3 AM
0 3 * * 0 /usr/local/bin/website-manager ssl-renew all
```

### Manual Backup

```bash
# Backup database
sudo website-manager db-backup

# Manual site backup
sudo tar -czf /var/www/backups/example.com_$(date +%Y%m%d).tar.gz /var/www/sites/example.com
```

### Recovery

```bash
# Restore from trash (soft delete)
sudo mv /var/www/backups/trash/example.com_20240101_120000 /var/www/sites/example.com

# Restore database
sudo gunzip /var/www/backups/database/sites_20240101.db.gz
sudo cp /var/www/backups/database/sites_20240101.db /var/www/sites.db
```

## 🔧 Advanced Usage

### Scripting

```bash
# Non-interactive usage
export DOMAIN="example.com"
sudo website-manager info "$DOMAIN"

# Batch operations
for domain in $(sudo website-manager list | tail -n +2 | awk '{print $3}'); do
    sudo website-manager ssl-renew "$domain"
done
```

### Integration

```bash
# Get site info as JSON
sudo sqlite3 /var/www/sites.db "SELECT json_object('domain', domain, 'php_version', php_version) FROM sites WHERE domain='example.com';"

# Trigger from external scripts
sudo website-manager create < site-config.txt
```

## 📝 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🤝 Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests if applicable
5. Submit a pull request

## 📞 Support

- **Issues**: https://github.com/akmalfadli/website-manager/issues
- **Documentation**: https://github.com/akmalfadli/website-manager/wiki
- **Email**: support@perwirateknologi.com

## 🙏 Acknowledgments

Built with security and production-readiness in mind.

---

**Website Manager v4.0.0** - Production-Ready Website Management
