#!/bin/bash

# System Health Monitoring Script
# Usage: ./system_health.sh [--log-file /path/to/logfile]

# Default thresholds
CPU_THRESHOLD=80
MEMORY_THRESHOLD=85
DISK_THRESHOLD=90
PROCESS_THRESHOLD=50  # Max processes per user

# Default log file
LOG_FILE="/var/log/system_health.log"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --log-file)
            LOG_FILE="$2"
            shift 2
            ;;
        --cpu-threshold)
            CPU_THRESHOLD="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Function to log messages
log_message() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] $message" | tee -a "$LOG_FILE"
}

# Function to check CPU usage
check_cpu_usage() {
    local cpu_usage=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    local cpu_usage_int=${cpu_usage%.*}
    
    if [ $cpu_usage_int -gt $CPU_THRESHOLD ]; then
        log_message "ALERT: High CPU usage: ${cpu_usage}% (Threshold: ${CPU_THRESHOLD}%)"
        return 1
    else
        log_message "INFO: CPU usage: ${cpu_usage}% (OK)"
        return 0
    fi
}

# Function to check memory usage
check_memory_usage() {
    local memory_info=$(free | grep Mem)
    local total_mem=$(echo $memory_info | awk '{print $2}')
    local used_mem=$(echo $memory_info | awk '{print $3}')
    local memory_usage=$(( (used_mem * 100) / total_mem ))
    
    if [ $memory_usage -gt $MEMORY_THRESHOLD ]; then
        log_message "ALERT: High memory usage: ${memory_usage}% (Threshold: ${MEMORY_THRESHOLD}%)"
        return 1
    else
        log_message "INFO: Memory usage: ${memory_usage}% (OK)"
        return 0
    fi
}

# Function to check disk space
check_disk_space() {
    local alerts=()
    
    # Check root filesystem and other mounted filesystems
    while IFS= read -r line; do
        local usage=$(echo "$line" | awk '{print $5}' | sed 's/%//')
        local partition=$(echo "$line" | awk '{print $6}')
        
        if [ $usage -gt $DISK_THRESHOLD ]; then
            alerts+=("$partition: ${usage}%")
        fi
    done < <(df -h | grep -vE '^Filesystem|tmpfs|cdrom')
    
    if [ ${#alerts[@]} -gt 0 ]; then
        log_message "ALERT: High disk usage: ${alerts[*]} (Threshold: ${DISK_THRESHOLD}%)"
        return 1
    else
        log_message "INFO: Disk usage: OK"
        return 0
    fi
}

# Function to check running processes
check_processes() {
    local user_processes=$(ps aux | awk '{print $1}' | sort | uniq -c | sort -nr | head -10)
    local high_process_users=""
    
    while read -r count user; do
        if [ $count -gt $PROCESS_THRESHOLD ]; then
            high_process_users+=" $user($count)"
        fi
    done <<< "$user_processes"
    
    if [ -n "$high_process_users" ]; then
        log_message "ALERT: High process count users:${high_process_users} (Threshold: ${PROCESS_THRESHOLD})"
        return 1
    else
        log_message "INFO: Process count: OK"
        return 0
    fi
}

# Function to check load average
check_load_average() {
    local load_avg=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | sed 's/,//')
    local cores=$(nproc)
    local load_per_core=$(echo "scale=2; $load_avg / $cores" | bc)
    
    if (( $(echo "$load_per_core > 1.0" | bc -l) )); then
        log_message "WARNING: High load average: $load_avg (Per core: $load_per_core)"
        return 1
    else
        log_message "INFO: Load average: $load_avg (OK)"
        return 0
    fi
}

# Main monitoring function
main() {
    log_message "=== System Health Check Started ==="
    
    # Perform all checks
    check_cpu_usage
    check_memory_usage
    check_disk_space
    check_processes
    check_load_average
    
    log_message "=== System Health Check Completed ==="
    echo "Check complete. Log written to: $LOG_FILE"
}

# Run main function
main