# Website Manager - Quick Start Guide

## 5-Minute Setup

### 1. Install (2 minutes)

```bash
# Install dependencies
sudo apt update
sudo apt install -y nginx mysql-server sqlite3 certbot python3-certbot-nginx rsync php8.2-fpm php8.2-mysql

# Clone and install
git clone hhttps://github.com/akmalfadli/website-manager.git
cd website-manager
sudo ./install.sh
```

### 2. Configure (1 minute)

```bash
# Edit configuration
sudo nano /etc/website-manager/config.env

# Set at minimum:
# - WM_CERTBOT_EMAIL (your email for SSL)
# - WM_PHP_DEFAULT_VERSION (e.g., 8.2)
```

### 3. Create Your First Site (2 minutes)

```bash
sudo website-manager create
```

Follow the prompts:

- **Website Name**: My First Site
- **Domain**: example.com
- **Database Name**: example_db
- **Database User**: example_user
- **Database Password**: (min 12 chars)
- **PHP Version**: 8.2
- **Site Type**: Laravel
- **SSL Email**: your@email.com

## Common Tasks

### List All Sites

```bash
website-manager list
```

### View Site Details

```bash
website-manager info example.com
```

### Renew SSL Certificate

```bash
website-manager ssl-renew example.com
```

### Change PHP Version

```bash
website-manager php-change
```

### Delete a Site

```bash
website-manager delete example.com
```

### View Logs

```bash
website-manager logs 50
```

## File Locations

```
📁 Sites:          /var/www/sites/example.com/
📁 Nginx Config:   /etc/nginx/sites-available/example.com
📁 PHP Pool:       /etc/php/8.2/fpm/pool.d/example.com.conf
📁 Logs:           /var/log/website-manager/
📁 Backups:        /var/www/backups/
📁 Database:       /var/www/sites.db
📁 Config:         /etc/website-manager/config.env
```

## Typical Site Structure

```
/var/www/sites/example.com/
├── public/              # Web root (document root)
│   ├── index.php
│   └── .htaccess
├── storage/             # Writable storage
│   ├── app/
│   ├── framework/
│   └── logs/
├── tmp/                 # PHP temporary files
└── sessions/            # PHP sessions
```

## Default Permissions

```
Directories: 750 (rwxr-x---)
Files:       640 (rw-r-----)
Owner:       web_sitename:www-data
```

## PHP Configuration per Site

Each site gets its own:

- ✅ Dedicated Unix socket
- ✅ Separate error log
- ✅ Isolated temp directory
- ✅ Private session storage
- ✅ Resource limits
- ✅ Security restrictions

## Nginx Configuration Templates

### Laravel

- Routes via index.php
- Static file serving
- Security headers
- Upload protection

### WordPress

- Permalink support
- wp-admin protection
- Upload security
- xmlrpc.php disabled

### Static

- HTML/CSS/JS serving
- Long cache headers
- No PHP execution

## Security Features

- 🔒 Each site runs as its own user
- 🔒 Restricted file permissions
- 🔒 PHP dangerous functions disabled
- 🔒 Open basedir restriction
- 🔒 No password in logs
- 🔒 Input validation
- 🔒 SQL injection protection

## Automated Tasks

### Cron Jobs (Auto-configured)

```
Daily   02:00 - Database backup
Weekly  03:00 - SSL renewal
```

### Log Rotation

```
Daily rotation
30 days retention
Automatic compression
```

## Troubleshooting

### Site Not Working?

1. **Check site exists**

   ```bash
   website-manager info example.com
   ```

2. **Check nginx**

   ```bash
   nginx -t
   systemctl status nginx
   ```

3. **Check PHP-FPM**

   ```bash
   systemctl status php8.2-fpm
   ```

4. **Check logs**
   ```bash
   tail /var/log/nginx/example.com_error.log
   tail /var/log/website-manager/app.log
   ```

### SSL Issues?

1. **Check certificate**

   ```bash
   certbot certificates --cert-name example.com
   ```

2. **Test renewal**

   ```bash
   certbot renew --cert-name example.com --dry-run
   ```

3. **Manual renewal**
   ```bash
   website-manager ssl-renew example.com
   ```

### Database Issues?

1. **Check MySQL**

   ```bash
   systemctl status mysql
   mysql -e "SHOW DATABASES;"
   ```

2. **Check database size**
   ```bash
   website-manager info example.com
   ```

### Permission Issues?

1. **Reset permissions**
   ```bash
   # Replace web_example with actual user
   sudo chown -R web_example:www-data /var/www/sites/example.com
   sudo find /var/www/sites/example.com -type d -exec chmod 750 {} \;
   sudo find /var/www/sites/example.com -type f -exec chmod 640 {} \;
   ```

## Best Practices

### Before Creating Sites

1. ✅ Ensure sufficient disk space (1GB+ recommended)
2. ✅ Have database credentials ready
3. ✅ Domain DNS configured
4. ✅ Valid email for SSL
5. ✅ Choose appropriate PHP version

### After Creating Sites

1. ✅ Deploy application code
2. ✅ Configure `.env` file
3. ✅ Run database migrations
4. ✅ Set up cron jobs (if needed)
5. ✅ Test functionality
6. ✅ Monitor logs

### Regular Maintenance

1. ✅ Check logs weekly
2. ✅ Renew SSL before expiry
3. ✅ Update system packages
4. ✅ Monitor disk space
5. ✅ Test backups monthly
6. ✅ Review audit log

## Getting Help

```bash
# Show help
website-manager help

# Show version
website-manager version

# View recent logs
website-manager logs

# View audit trail
website-manager audit
```

## Next Steps

After mastering the basics:

1. 📚 Read full documentation: `README.md`
2. 🔧 Review configuration: `/etc/website-manager/config.env`
3. 🔒 Follow security guide in README
4. 📊 Set up monitoring
5. 🔄 Configure backups
6. 📞 Set up notifications

## Resources

- **Full Documentation**: README.md
- **Changelog**: CHANGELOG.md
- **Deployment Guide**: DEPLOYMENT.md
- **Configuration**: /etc/website-manager/config.env
- **Logs**: /var/log/website-manager/
- **Issues**: https://github.com/akmalfadli/website-manager/issues

---

**Ready to create sites in production!** 🚀

For detailed information, see the comprehensive README.md file.
