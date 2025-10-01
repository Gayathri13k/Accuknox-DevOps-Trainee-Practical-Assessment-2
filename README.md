# System Health Monitor

A simple bash script to monitor your Linux system's health and alert when resources run low.

## What It Checks
- **CPU Usage** - Alerts if over 80%
- **Memory Usage** - Alerts if over 85% 
- **Disk Space** - Alerts if any partition over 90%
- **Running Processes** - Alerts if any user has over 50 processes
- **System Load** - Warns if load average is high

## Quick Start

```bash
# Make script executable
chmod +x system_health.sh

# Run basic check
./system_health.sh

# Run with custom log file
./system_health.sh --log-file /var/log/my_health.log

# Run with higher CPU threshold
./system_health.sh --cpu-threshold 90
```

## Configuration

Edit these thresholds in the script:
```bash
CPU_THRESHOLD=80          # Alert if CPU > 80%
MEMORY_THRESHOLD=85       # Alert if Memory > 85%
DISK_THRESHOLD=90         # Alert if Disk > 90%
PROCESS_THRESHOLD=50      # Alert if user processes > 50
```

## Sample Output
```
[2024-01-15 10:30:45] INFO: CPU usage: 45% (OK)
[2024-01-15 10:30:45] ALERT: High disk usage: /home: 95%
[2024-01-15 10:30:45] INFO: Process count: OK
```

## Automated Monitoring

Add to crontab for regular checks:
```bash
# Edit crontab
crontab -e

# Check every 5 minutes
*/5 * * * * /path/to/system_health.sh

# Check every hour and email alerts
0 * * * * /path/to/system_health.sh --log-file /var/log/health.log
```

## Troubleshooting

**Permission denied?**
```bash
chmod +x system_health.sh
```

**Script not found?**
```bash
# Use full path
/home/user/scripts/system_health.sh

# Or navigate to script directory
cd /path/to/script
./system_health.sh
```

**No alerts?**
- Check thresholds in script
- Verify log file location
- Check system has necessary tools (top, free, df, ps)

**Log file location:**
- Default: `/var/log/system_health.log`
- Custom: Specify with `--log-file` option
```

## File 2: `app_health_README.md`

```markdown
# Application Health Checker

A bash script to check if your applications, services, or websites are running properly.

## 🎯 What It Can Check
- **Websites/APIs** - HTTP status codes (200 = good, 404/500 = bad)
- **System Services** - nginx, mysql, apache, etc.
- **TCP Ports** - localhost:8080, database:3306, etc.

## 🚀 Quick Start

```bash
# Make script executable
chmod +x app_health.sh

# Check a website
./app_health.sh https://google.com

# Check a service
./app_health.sh nginx

# Check a port
./app_health.sh localhost:8080
```

## Advanced Usage

```bash
# Continuous monitoring (checks every 30 seconds)
./app_health.sh -c -i 30 https://myapp.com

# Faster checks with shorter timeout
./app_health.sh -t 5 -r 2 https://api.example.com

# Verbose output for debugging
./app_health.sh -v nginx

# Send email alerts (configure email in script)
./app_health.sh -c -e admin@company.com https://myapp.com
```

## Full Options

```bash
-c, --continuous    # Keep checking forever
-i, --interval SEC  # Check every X seconds (default: 60)
-t, --timeout SEC   # Request timeout (default: 10)
-r, --retries NUM   # Retry failed checks (default: 3)
-v, --verbose       # Show detailed output
-e, --email EMAIL   # Send alerts to email
-h, --help          # Show help message
```

## Sample Output

**Website Check:**
```
Checking: https://google.com
Time: Mon Jan 15 10:30:45 UTC 2024
Status: HTTP 200
✓ Application is UP
```

**Service Check:**
```
Checking: nginx
Time: Mon Jan 15 10:30:45 UTC 2024
✓ Service nginx is RUNNING
```

**Port Check:**
```
Checking: localhost:3000
Time: Mon Jan 15 10:30:45 UTC 2024
✓ Port 3000 on localhost is OPEN
```

**Error Example:**
```
Checking: https://down-site.com
Time: Mon Jan 15 10:30:45 UTC 2024
✗ Application is DOWN (connection failed)
```

# Continuous Monitoring

**For critical applications:**
```bash
# Run in background, check every 30 seconds
nohup ./app_health.sh -c -i 30 https://production-app.com &

# Monitor multiple services (run in separate terminals)
./app_health.sh -c -i 60 nginx
./app_health.sh -c -i 60 mysql
./app_health.sh -c -i 30 https://api.company.com
```

## Troubleshooting

**"Command not found"?**
```bash
# Install curl if missing
sudo apt install curl  # Ubuntu/Debian
sudo yum install curl  # CentOS/RHEL
```

**Service not found?**
```bash
# Check service name
systemctl list-units --type=service

# Use correct service name
./app_health.sh nginx.service
```

**Permission issues?**
```bash
# Make script executable
chmod +x app_health.sh

# Run with proper permissions
sudo ./app_health.sh mysql
```

**Port check fails?**
```bash
# Check if port is actually open
netstat -tulpn | grep :8080
ss -tulpn | grep :8080
```

**Continuous mode won't stop?**
```bash
# Press Ctrl+C to stop
# Or find and kill the process
ps aux | grep app_health
kill [process_id]
```
