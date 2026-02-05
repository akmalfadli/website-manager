# Changelog

All notable changes to Website Manager are documented in this file.

## [4.0.0] - 2024-02-05

### 🎉 Complete Rewrite - Production Ready

This version represents a complete refactoring of the original script with enterprise-grade features and security.

### Added

#### Security

- ✅ Comprehensive input validation for all user inputs
- ✅ SQL injection protection with parameterized queries
- ✅ Command injection protection with proper escaping
- ✅ Secure password handling (no passwords in process lists/logs)
- ✅ User isolation - each site runs under dedicated Linux user
- ✅ Restrictive file permissions (750/640)
- ✅ PHP security: disabled dangerous functions, open_basedir restriction
- ✅ Nginx security headers and upload directory protection
- ✅ Rollback mechanism for failed operations

#### Features

- ✅ Modular architecture with separate library files
- ✅ Structured logging with levels (DEBUG, INFO, WARN, ERROR)
- ✅ Comprehensive audit logging for all operations
- ✅ Database schema with foreign keys and indexes
- ✅ Support for multiple site types (Laravel, WordPress, Static, Generic)
- ✅ PHP version selection and switching
- ✅ Automatic SSL certificate installation
- ✅ Soft delete with trash recovery
- ✅ Site metadata support
- ✅ Backup logging and tracking
- ✅ Configuration file system
- ✅ Automated installer
- ✅ Log rotation
- ✅ Cron job setup
- ✅ CLI with multiple commands

#### Libraries

- ✅ `logger.sh` - Structured logging with color support
- ✅ `validator.sh` - Input validation and sanitization
- ✅ `database.sh` - SQLite operations with migrations
- ✅ `mysql.sh` - MySQL database management
- ✅ `php.sh` - PHP-FPM pool management
- ✅ `nginx.sh` - Nginx configuration management
- ✅ `site.sh` - High-level site operations

#### Commands

- ✅ `create` - Interactive site creation
- ✅ `list` - List all sites
- ✅ `info` - Show site details
- ✅ `delete` - Delete site (with soft delete option)
- ✅ `ssl-renew` - Renew SSL certificates
- ✅ `ssl-status` - Check SSL status
- ✅ `php-change` - Change PHP version
- ✅ `db-backup` - Backup sites database
- ✅ `db-check` - Check database integrity
- ✅ `logs` - View application logs
- ✅ `audit` - View audit log
- ✅ `version` - Show version info
- ✅ `help` - Show help

#### Documentation

- ✅ Comprehensive README with examples
- ✅ Installation guide
- ✅ Configuration reference
- ✅ Security best practices
- ✅ Troubleshooting guide
- ✅ Monitoring guide

### Changed

#### From v3.1 to v4.0

**Architecture**

- ❌ Single monolithic script
- ✅ Modular library system

**Security**

- ❌ No input validation
- ✅ Comprehensive validation
- ❌ SQL injection vulnerable
- ✅ SQL injection protected
- ❌ Command injection vulnerable
- ✅ Command injection protected
- ❌ Passwords in process list
- ✅ Secure password handling

**Error Handling**

- ❌ No rollback
- ✅ Automatic rollback on failure
- ❌ Silent failures
- ✅ Comprehensive error logging

**File Permissions**

- ❌ All files owned by www-data
- ✅ Dedicated user per site
- ❌ Loose permissions
- ✅ Restrictive permissions (750/640)

**Configuration**

- ❌ Hardcoded settings
- ✅ External configuration file
- ❌ Hardcoded credentials
- ✅ Secure credential storage

**Database**

- ❌ Basic schema
- ✅ Advanced schema with foreign keys, indexes
- ❌ No audit trail
- ✅ Comprehensive audit logging
- ❌ No metadata support
- ✅ Flexible metadata system

**Logging**

- ❌ Basic echo statements
- ✅ Structured logging with levels
- ❌ No log rotation
- ✅ Automatic log rotation

### Removed

Features intentionally not ported (pending reimplementation):

- ❌ `migrate_site()` - Needs security review
- ❌ `backup_site()` - Needs complete rewrite
- ❌ `edit_config()` - Unsafe direct editing
- ❌ `auto_backup_all()` - Needs optimization
- ❌ Telegram notifications - Needs proper implementation
- ❌ Google Drive integration - Needs proper implementation

### Fixed

**Critical Security Issues**

- 🔒 SQL injection in all database operations
- 🔒 Command injection via domain names
- 🔒 Command injection via database names
- 🔒 Password exposure in process list
- 🔒 Unsafe file permissions
- 🔒 Missing input validation
- 🔒 No rollback on failures
- 🔒 TOCTOU race conditions

**Operational Issues**

- 🐛 No error handling
- 🐛 Silent failures
- 🐛 Inconsistent state after failures
- 🐛 No logging
- 🐛 Hardcoded paths
- 🐛 No configuration management

## [3.1] - Original Version

### Issues Identified

**Critical (P0)**

1. SQL injection vulnerabilities (SQLite and MySQL)
2. Command injection via unsanitized inputs
3. Password exposure in command line
4. Missing input validation
5. Unsafe file permissions
6. No rollback mechanism

**High (P1)** 7. Missing error handling 8. Insecure password handling 9. No audit logging 10. Race conditions in user creation 11. Command injection in nginx config 12. Certbot failures hidden by `|| true`

**Medium (P2)** 13. Missing disk space checks 14. No PHP service checks 15. Unsafe sed operations 16. Missing MySQL connection tests 17. No database size limits 18. Weak PHP security settings

**Low (P3)** 19. No logging system 20. Hardcoded credentials 21. No dry-run mode 22. Missing health checks 23. No monitoring integration

## Migration Guide: v3.1 → v4.0

### Before Migration

1. **Backup Everything**

   ```bash
   # Backup database
   cp /var/www/sites.db /var/www/sites.db.backup

   # Backup sites
   tar -czf /root/sites-backup.tar.gz /var/www/sites

   # Backup nginx configs
   tar -czf /root/nginx-backup.tar.gz /etc/nginx/sites-available
   ```

2. **Document Current Sites**

   ```bash
   # List all sites
   sqlite3 /var/www/sites.db "SELECT * FROM sites;" > /root/sites-list.txt
   ```

3. **Test on Staging First**
   - Never deploy directly to production
   - Test full workflow on staging server
   - Verify all sites work correctly

### Migration Steps

1. **Install v4.0**

   ```bash
   cd /opt
   git clone https://github.com/akmalfadli/website-manager.git
   cd website-manager
   sudo ./install.sh
   ```

2. **Migrate Database Schema**

   ```bash
   # v4.0 will auto-migrate on first run
   sudo website-manager version
   ```

3. **Verify Configuration**

   ```bash
   sudo nano /etc/website-manager/config.env
   # Adjust paths if different from defaults
   ```

4. **Test with New Site**

   ```bash
   # Create a test site first
   sudo website-manager create
   # Verify it works before touching existing sites
   ```

5. **No Automatic Migration of Existing Sites**
   - v4.0 won't modify existing sites automatically
   - Existing sites in database will be visible
   - PHP pools and nginx configs remain unchanged
   - Manual intervention needed for full v4.0 benefits

### Post-Migration

1. **Verify All Sites**

   ```bash
   sudo website-manager list
   # Check each site is listed
   ```

2. **Update Cron Jobs**

   ```bash
   crontab -l
   # Old v3.1 cron jobs can be removed
   # v4.0 cron jobs added by installer
   ```

3. **Monitor Logs**
   ```bash
   tail -f /var/log/website-manager/app.log
   ```

## Upgrade Path

### From v3.1

1. Full backup required
2. Install v4.0 alongside (different paths)
3. Migrate database schema
4. Test thoroughly before removing v3.1

### Future Versions

- v4.1: Backup/restore functionality
- v4.2: Site migration tools
- v4.3: Monitoring integration
- v4.4: API interface
- v5.0: Multi-server support

## Breaking Changes

### v3.1 → v4.0

1. **Command Line Interface**
   - Old: `./script.sh` with menu
   - New: `website-manager <command>`

2. **Configuration**
   - Old: Variables in script
   - New: `/etc/website-manager/config.env`

3. **File Locations**
   - Old: Script in any location
   - New: `/opt/website-manager/`

4. **User Ownership**
   - Old: All files owned by www-data
   - New: Dedicated user per site

5. **Database Schema**
   - Old: Basic columns
   - New: Additional columns, foreign keys, indexes

6. **Missing Features**
   - Migration tool (coming in v4.1)
   - Backup tool (coming in v4.1)
   - Telegram notifications (coming in v4.2)

## Support Policy

- **v4.0**: Active development, security updates
- **v3.1**: No longer supported, upgrade recommended
- **Security issues**: Reported via security@yourcompany.com

## Deprecation Notices

None for v4.0 (initial production release)

## Known Issues

1. **Large File Uploads**
   - Default PHP limits may need adjustment
   - Edit per-site pool config if needed

2. **MySQL Remote Access**
   - Only localhost access configured
   - Requires manual configuration for remote

3. **Backup Functionality**
   - Full backup tool not yet implemented
   - Use manual backup methods for now

## Future Roadmap

### v4.1 (Planned)

- [ ] Complete backup/restore functionality
- [ ] Site migration tool
- [ ] Import from v3.1 tool

### v4.2 (Planned)

- [ ] Telegram notifications
- [ ] Email notifications
- [ ] Monitoring integration
- [ ] Health checks

### v4.3 (Planned)

- [ ] Web interface
- [ ] API endpoints
- [ ] Multi-user support

### v5.0 (Future)

- [ ] Multi-server support
- [ ] Load balancer integration
- [ ] Container support
