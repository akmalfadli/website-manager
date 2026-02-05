# Production Deployment Checklist

## Pre-Deployment

### System Requirements

- [ ] Ubuntu 20.04+ or Debian 10+ server
- [ ] Minimum 2GB RAM
- [ ] Minimum 10GB free disk space
- [ ] Root/sudo access
- [ ] Static IP address or domain

### Backup Current System

- [ ] Backup existing nginx configs: `tar -czf nginx-backup.tar.gz /etc/nginx`
- [ ] Backup existing sites: `tar -czf sites-backup.tar.gz /var/www`
- [ ] Backup MySQL databases: `mysqldump --all-databases > all-databases.sql`
- [ ] Document current configuration
- [ ] Create restore plan

### Install Dependencies

- [ ] Update system: `apt update && apt upgrade -y`
- [ ] Install Nginx: `apt install -y nginx`
- [ ] Install MySQL: `apt install -y mysql-server`
- [ ] Install SQLite: `apt install -y sqlite3`
- [ ] Install Certbot: `apt install -y certbot python3-certbot-nginx`
- [ ] Install utilities: `apt install -y rsync curl wget`
- [ ] Install PHP-FPM: `apt install -y php8.2-fpm php8.2-mysql php8.2-cli php8.2-common`
- [ ] Install additional PHP modules: `apt install -y php8.2-mbstring php8.2-xml php8.2-curl`

### Verify Services

- [ ] Nginx running: `systemctl status nginx`
- [ ] MySQL running: `systemctl status mysql`
- [ ] PHP-FPM running: `systemctl status php8.2-fpm`
- [ ] All services enabled: `systemctl enable nginx mysql php8.2-fpm`

### Security Hardening

- [ ] Run MySQL secure installation: `mysql_secure_installation`
- [ ] Configure firewall:
  ```bash
  ufw allow 22/tcp
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw enable
  ```
- [ ] Install fail2ban: `apt install -y fail2ban`
- [ ] Enable automatic security updates:
  ```bash
  apt install -y unattended-upgrades
  dpkg-reconfigure -plow unattended-upgrades
  ```
- [ ] Set up SSH key authentication
- [ ] Disable root SSH login
- [ ] Configure fail2ban for SSH and nginx

## Installation

### Install Website Manager

- [ ] Clone repository: `git clone https://github.com/akmalfadli/website-manager.git`
- [ ] Navigate to directory: `cd website-manager`
- [ ] Review installer: `cat install.sh`
- [ ] Run installer: `sudo ./install.sh`
- [ ] Verify installation: `website-manager version`

### Configuration

- [ ] Edit config file: `nano /etc/website-manager/config.env`
- [ ] Set PHP default version
- [ ] Configure resource limits
- [ ] Set minimum password length
- [ ] Configure backup retention
- [ ] Set SSL email (if different from default)
- [ ] Configure notifications (optional):
  - [ ] Telegram bot token
  - [ ] Telegram chat ID
- [ ] Save and verify: `cat /etc/website-manager/config.env`

### File Permissions

- [ ] Verify config permissions: `ls -la /etc/website-manager/config.env` (should be 600)
- [ ] Verify log directory: `ls -ld /var/log/website-manager` (should be 755)
- [ ] Verify backup directory: `ls -ld /var/www/backups` (should be 755)
- [ ] Verify sites directory: `ls -ld /var/www/sites` (should be 755)

## Testing

### Basic Functionality Tests

- [ ] Test MySQL connection: `mysql -e "SELECT 1;"`
- [ ] Test nginx config: `nginx -t`
- [ ] Test PHP-FPM: `systemctl status php8.2-fpm`
- [ ] Test CLI: `website-manager help`
- [ ] Test logging: `website-manager version && cat /var/log/website-manager/app.log`

### Create Test Site

- [ ] Run: `website-manager create`
- [ ] Enter test data:
  - Name: "Test Site"
  - Domain: "test.example.com" (use valid test domain)
  - Database: "test_db"
  - User: "test_user"
  - Password: (strong password)
  - PHP: (select available version)
  - Type: Laravel
  - SSL: (skip for test)
- [ ] Verify site created: `website-manager list`
- [ ] Check site info: `website-manager info test.example.com`
- [ ] Verify nginx config: `cat /etc/nginx/sites-available/test.example.com`
- [ ] Verify PHP pool: `cat /etc/php/8.2/fpm/pool.d/test.example.com.conf`
- [ ] Verify database: `mysql -e "SHOW DATABASES;" | grep test_db`
- [ ] Verify user: `mysql -e "SELECT User FROM mysql.user;" | grep test_user`
- [ ] Verify Linux user: `id web_test`
- [ ] Verify file permissions: `ls -la /var/www/sites/test.example.com`

### Test Site Functionality

- [ ] Create test file: `echo "<?php phpinfo();" > /var/www/sites/test.example.com/public/info.php`
- [ ] Set permissions: `chown web_test:www-data /var/www/sites/test.example.com/public/info.php`
- [ ] Access via browser: `http://test.example.com/info.php`
- [ ] Verify PHP info displays
- [ ] Remove test file: `rm /var/www/sites/test.example.com/public/info.php`

### Test Deletion

- [ ] Delete test site: `website-manager delete test.example.com`
- [ ] Verify site removed: `website-manager list`
- [ ] Verify nginx config removed: `ls /etc/nginx/sites-available/test.example.com` (should not exist)
- [ ] Verify moved to trash: `ls /var/www/backups/trash/`

### Security Tests

- [ ] Test input validation with invalid domain: Try `../../../etc/passwd`
- [ ] Test SQL injection: Try database name with `'; DROP TABLE sites;--`
- [ ] Verify password not in logs: `grep -i "password" /var/log/website-manager/app.log`
- [ ] Test file permissions are restrictive
- [ ] Verify PHP functions disabled: Check pool config

### Performance Tests

- [ ] Check disk usage: `df -h`
- [ ] Check memory usage: `free -h`
- [ ] Monitor during site creation: `top` or `htop`
- [ ] Check log file size: `ls -lh /var/log/website-manager/app.log`

## Production Deployment

### Pre-Production Checklist

- [ ] All tests passed
- [ ] Configuration reviewed and approved
- [ ] Backup strategy in place
- [ ] Monitoring configured
- [ ] Documentation reviewed
- [ ] Team trained on new system

### Create First Production Site

- [ ] Run: `website-manager create`
- [ ] Use production values
- [ ] Enable SSL certificate
- [ ] Verify site accessible
- [ ] Test all functionality
- [ ] Monitor logs: `tail -f /var/log/website-manager/app.log`

### Verify Cron Jobs

- [ ] Check crontab: `crontab -l`
- [ ] Verify SSL renewal cron exists
- [ ] Verify database backup cron exists
- [ ] Test cron manually:
  ```bash
  /usr/local/bin/website-manager db-backup
  /usr/local/bin/website-manager ssl-renew all
  ```
- [ ] Check cron logs: `cat /var/log/website-manager/cron.log`

### Log Rotation

- [ ] Verify logrotate config: `cat /etc/logrotate.d/website-manager`
- [ ] Test logrotate: `logrotate -f /etc/logrotate.d/website-manager`
- [ ] Verify old logs compressed: `ls -la /var/log/website-manager/`

## Monitoring Setup

### Application Monitoring

- [ ] Set up log monitoring
- [ ] Configure alerts for errors
- [ ] Monitor disk space usage
- [ ] Monitor database size
- [ ] Track site count
- [ ] Monitor SSL expiration dates

### System Monitoring

- [ ] Monitor CPU usage
- [ ] Monitor memory usage
- [ ] Monitor disk I/O
- [ ] Monitor network traffic
- [ ] Monitor nginx connections
- [ ] Monitor MySQL connections
- [ ] Monitor PHP-FPM processes

### Health Checks

- [ ] Create health check endpoint
- [ ] Configure uptime monitoring
- [ ] Set up SSL monitoring
- [ ] Configure disk space alerts
- [ ] Set up backup verification

## Documentation

### Internal Documentation

- [ ] Document server configuration
- [ ] Create runbook for common tasks
- [ ] Document backup/restore procedures
- [ ] Create incident response plan
- [ ] Document escalation procedures

### Team Training

- [ ] Train team on new CLI
- [ ] Review security best practices
- [ ] Practice site creation
- [ ] Practice site deletion
- [ ] Practice SSL renewal
- [ ] Practice troubleshooting

## Post-Deployment

### Verification (Day 1)

- [ ] All services running
- [ ] No errors in logs
- [ ] SSL certificates valid
- [ ] Backups running
- [ ] Monitoring active
- [ ] Team can access system

### Week 1 Review

- [ ] Review all logs
- [ ] Check backup integrity
- [ ] Verify SSL renewals working
- [ ] Check disk space trends
- [ ] Review performance metrics
- [ ] Address any issues

### Month 1 Review

- [ ] Performance analysis
- [ ] Security audit
- [ ] Backup testing
- [ ] Documentation updates
- [ ] Process improvements
- [ ] Team feedback

## Rollback Plan

### If Issues Occur

1. **Stop new deployments**
   - [ ] Prevent new sites from being created
   - [ ] Document the issue

2. **Assess impact**
   - [ ] Which sites are affected?
   - [ ] What functionality is broken?
   - [ ] Is data at risk?

3. **Quick fixes**
   - [ ] Check logs: `website-manager logs`
   - [ ] Verify services: `systemctl status nginx mysql php*-fpm`
   - [ ] Check disk space: `df -h`

4. **Rollback if needed**
   - [ ] Disable new website manager: `mv /usr/local/bin/website-manager /usr/local/bin/website-manager.disabled`
   - [ ] Restore old configs if available
   - [ ] Restore database from backup
   - [ ] Restore site files from backup
   - [ ] Document what was rolled back

5. **Post-incident**
   - [ ] Root cause analysis
   - [ ] Update deployment checklist
   - [ ] Fix and retest
   - [ ] Schedule re-deployment

## Maintenance Schedule

### Daily

- [ ] Check application logs for errors
- [ ] Monitor disk space
- [ ] Verify backups completed

### Weekly

- [ ] Review audit log
- [ ] Check SSL certificate expiration
- [ ] Review performance metrics
- [ ] Update security patches

### Monthly

- [ ] Test backup restoration
- [ ] Review and rotate logs
- [ ] Check for updates
- [ ] Security audit
- [ ] Performance optimization

### Quarterly

- [ ] Full security audit
- [ ] Disaster recovery drill
- [ ] Documentation review
- [ ] Process improvement review

## Emergency Contacts

- [ ] Server administrator: ******\_\_\_******
- [ ] Database administrator: ******\_\_\_******
- [ ] Security team: ******\_\_\_******
- [ ] On-call engineer: ******\_\_\_******
- [ ] Escalation manager: ******\_\_\_******

## Sign-off

- [ ] System Administrator: ******\_\_\_****** Date: **\_\_\_**
- [ ] Security Officer: ******\_\_\_****** Date: **\_\_\_**
- [ ] Operations Manager: ******\_\_\_****** Date: **\_\_\_**

---

**Notes:**

- Keep this checklist updated as procedures change
- Review and update after each deployment
- Use as template for future deployments
- Share lessons learned with team
