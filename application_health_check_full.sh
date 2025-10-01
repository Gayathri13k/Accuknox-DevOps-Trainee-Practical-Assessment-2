#!/bin/bash

# Application Health Checker
# Usage: ./app_health.sh [options] <url_or_service>
# Example: ./app_health.sh https://api.example.com/health

# Configuration
DEFAULT_TIMEOUT=10
DEFAULT_RETRIES=3
CHECK_INTERVAL=60  # seconds for continuous monitoring
ALERT_EMAIL=""     # Set this for email alerts

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Status codes
STATUS_UP=0
STATUS_DOWN=1
STATUS_DEGRADED=2

# Global variables
TARGET=""
MODE="single"
CONTINUOUS=false
VERBOSE=false
TIMEOUT=$DEFAULT_TIMEOUT
RETRIES=$DEFAULT_RETRIES

# Function to display usage
usage() {
    cat << EOF
Application Health Checker

Usage: $0 [OPTIONS] <target>

TARGET can be:
  - URL: https://example.com/health
  - Service: nginx, mysql, apache2
  - Port: localhost:8080

OPTIONS:
  -c, --continuous    Continuous monitoring mode
  -i, --interval SEC  Check interval (default: 60s)
  -t, --timeout SEC   Request timeout (default: 10s)
  -r, --retries NUM   Number of retries (default: 3)
  -v, --verbose       Verbose output
  -e, --email EMAIL   Send alerts to email
  -h, --help          Show this help

EXAMPLES:
  $0 https://api.example.com/health
  $0 -c -i 30 nginx
  $0 --timeout 5 --retries 2 localhost:3000
EOF
}

# Function to check if a URL is accessible
check_url() {
    local url="$1"
    local timeout="$2"
    local response_code
    local response_time
    
    # Use curl to check the URL
    response_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout "$timeout" --max-time "$timeout" "$url" 2>/dev/null)
    local curl_exit=$?
    
    # If curl fails, return error
    if [ $curl_exit -ne 0 ]; then
        echo "curl_error:$curl_exit"
        return 1
    fi
    
    # Measure response time
    response_time=$(curl -s -o /dev/null -w "%{time_total}" --connect-timeout "$timeout" --max-time "$timeout" "$url" 2>/dev/null)
    
    echo "http_code:$response_code|response_time:$response_time"
    return 0
}

# Function to check if a service is running
check_service() {
    local service="$1"
    
    if systemctl is-active --quiet "$service" 2>/dev/null; then
        echo "service:active"
        return 0
    else
        echo "service:inactive"
        return 1
    fi
}

# Function to check if a port is listening
check_port() {
    local host_port="$1"
    local host="${host_port%:*}"
    local port="${host_port#*:}"
    
    if timeout "$TIMEOUT" bash -c "echo >/dev/tcp/$host/$port" 2>/dev/null; then
        echo "port:open"
        return 0
    else
        echo "port:closed"
        return 1
    fi
}

# Function to determine target type and check accordingly
check_target() {
    local target="$1"
    
    # Check if it's a URL
    if [[ "$target" =~ ^https?:// ]]; then
        check_url "$target" "$TIMEOUT"
        return $?
    
    # Check if it's a service name
    elif systemctl is-active "$target" &>/dev/null; then
        check_service "$target"
        return $?
    
    # Check if it's host:port format
    elif [[ "$target" =~ ^[a-zA-Z0-9.-]+:[0-9]+$ ]]; then
        check_port "$target"
        return $?
    
    else
        echo "unknown_target"
        return 1
    fi
}

# Function to perform health check with retries
perform_health_check() {
    local target="$1"
    local retries="$2"
    local attempt=1
    local result=""
    
    while [ $attempt -le $retries ]; do
        if [ "$VERBOSE" = true ]; then
            echo -e "${BLUE}Attempt $attempt/$retries: Checking $target...${NC}"
        fi
        
        result=$(check_target "$target")
        local check_result=$?
        
        if [ $check_result -eq 0 ]; then
            echo "$result"
            return $STATUS_UP
        fi
        
        if [ $attempt -lt $retries ]; then
            if [ "$VERBOSE" = true ]; then
                echo -e "${YELLOW}Check failed, retrying in 2 seconds...${NC}"
            fi
            sleep 2
        fi
        
        ((attempt++))
    done
    
    echo "$result"
    return $STATUS_DOWN
}

# Function to interpret check results
interpret_results() {
    local result="$1"
    local target="$2"
    
    # URL check results
    if [[ "$result" == http_code:* ]]; then
        local http_code=$(echo "$result" | grep -oP 'http_code:\K[0-9]+')
        local response_time=$(echo "$result" | grep -oP 'response_time:\K[0-9.]+')
        
        if [ "$http_code" -eq 200 ]; then
            echo -e "${GREEN}✓ Application is UP${NC}"
            echo "   HTTP Status: $http_code"
            echo "   Response Time: ${response_time}s"
            return $STATUS_UP
        elif [ "$http_code" -ge 500 ]; then
            echo -e "${RED}✗ Application is DOWN (Server Error: $http_code)${NC}"
            return $STATUS_DOWN
        elif [ "$http_code" -ge 400 ]; then
            echo -e "${YELLOW}⚠ Application is DEGRADED (Client Error: $http_code)${NC}"
            return $STATUS_DEGRADED
        else
            echo -e "${YELLOW}⚠ Application response unexpected: $http_code${NC}"
            return $STATUS_DEGRADED
        fi
    
    # Service check results
    elif [[ "$result" == service:* ]]; then
        local status=$(echo "$result" | cut -d: -f2)
        if [ "$status" = "active" ]; then
            echo -e "${GREEN}✓ Service is RUNNING${NC}"
            return $STATUS_UP
        else
            echo -e "${RED}✗ Service is STOPPED${NC}"
            return $STATUS_DOWN
        fi
    
    # Port check results
    elif [[ "$result" == port:* ]]; then
        local status=$(echo "$result" | cut -d: -f2)
        if [ "$status" = "open" ]; then
            echo -e "${GREEN}✓ Port is LISTENING${NC}"
            return $STATUS_UP
        else
            echo -e "${RED}✗ Port is CLOSED${NC}"
            return $STATUS_DOWN
        fi
    
    else
        echo -e "${RED}✗ Unable to check target: $target${NC}"
        return $STATUS_DOWN
    fi
}

# Function to send alert
send_alert() {
    local target="$1"
    local status="$2"
    local message="$3"
    
    if [ -n "$ALERT_EMAIL" ]; then
        echo "Alert for $target: $status - $message" | mail -s "Health Check Alert: $target is $status" "$ALERT_EMAIL"
    fi
    
    # You can add other alert methods here (Slack, Discord, etc.)
    echo -e "${RED}ALERT: $target - $status - $message${NC}"
}

# Function for single check mode
single_check() {
    local target="$1"
    
    echo -e "${BLUE}=== Application Health Check ===${NC}"
    echo "Target: $target"
    echo "Timeout: ${TIMEOUT}s"
    echo "Retries: $RETRIES"
    echo "Time: $(date)"
    echo ""
    
    local result
    result=$(perform_health_check "$target" "$RETRIES")
    local health_status=$?
    
    interpret_results "$result" "$target"
    
    echo ""
    echo -e "${BLUE}=== Check Complete ===${NC}"
    return $health_status
}

# Function for continuous monitoring mode
continuous_monitor() {
    local target="$1"
    local interval="$2"
    
    echo -e "${BLUE}=== Continuous Monitoring Started ===${NC}"
    echo "Target: $target"
    echo "Check Interval: ${interval}s"
    echo "Started at: $(date)"
    echo "Press Ctrl+C to stop"
    echo ""
    
    local consecutive_failures=0
    local max_consecutive_failures=3
    
    while true; do
        local result
        result=$(perform_health_check "$target" 1)  # Single retry for continuous mode
        local health_status=$?
        
        echo -n "[$(date '+%H:%M:%S')] "
        
        case $health_status in
            $STATUS_UP)
                echo -e "${GREEN}UP${NC} - $target"
                consecutive_failures=0
                ;;
            $STATUS_DEGRADED)
                echo -e "${YELLOW}DEGRADED${NC} - $target"
                consecutive_failures=0
                ;;
            $STATUS_DOWN)
                ((consecutive_failures++))
                echo -e "${RED}DOWN${NC} - $target (Failure #$consecutive_failures)"
                
                if [ $consecutive_failures -ge $max_consecutive_failures ]; then
                    send_alert "$target" "DOWN" "Consecutive failures: $consecutive_failures"
                fi
                ;;
        esac
        
        sleep "$interval"
    done
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -c|--continuous)
            CONTINUOUS=true
            shift
            ;;
        -i|--interval)
            CHECK_INTERVAL="$2"
            shift 2
            ;;
        -t|--timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        -r|--retries)
            RETRIES="$2"
            shift 2
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -e|--email)
            ALERT_EMAIL="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        -*)
            echo "Unknown option: $1"
            usage
            exit 1
            ;;
        *)
            TARGET="$1"
            shift
            ;;
    esac
done

# Validate target
if [ -z "$TARGET" ]; then
    echo "Error: Target not specified"
    usage
    exit 1
fi

# Main execution
if [ "$CONTINUOUS" = true ]; then
    # Set up trap for clean exit
    trap 'echo -e "\n${BLUE}=== Monitoring Stopped ===${NC}"; exit 0' INT TERM
    continuous_monitor "$TARGET" "$CHECK_INTERVAL"
else
    single_check "$TARGET"
    exit $?
fi