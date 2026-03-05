#!/bin/bash
#
# Title:         NullSec-NetMapper
# Author:        bad-antics (NullSec)
# Description:   Automated network mapping and service discovery
#                Performs ARP scan, port scan, OS fingerprinting,
#                and generates a structured loot report
# Category:      Recon
# Target:        Any network segment
# LED States:    SETUP=Magenta, ATTACK=Yellow, FINISH=Green, FAIL=Red
#
# Requirements:  nmap (install via opkg)

# ---- CONFIG ----
LOOT_DIR="/root/loot/netmapper"
SCAN_TIMEOUT=300  # 5 minute max scan time
TOP_PORTS=100     # Number of top ports to scan
# -----------------

LED SETUP

# Create loot directory
mkdir -p $LOOT_DIR

# Wait for network link
RETRY=0
while ! ifconfig eth0 | grep -q "inet addr"; do
    sleep 1
    RETRY=$((RETRY + 1))
    if [ $RETRY -gt 30 ]; then
        LED R SOLID  # Red = no network
        exit 1
    fi
done

# Get our network info
MY_IP=$(ifconfig eth0 | grep 'inet addr' | cut -d: -f2 | awk '{print $1}')
SUBNET=$(echo $MY_IP | cut -d. -f1-3).0/24
GATEWAY=$(ip route | grep default | awk '{print $3}')
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOOT_FILE="$LOOT_DIR/scan_${TIMESTAMP}.txt"

# Start scan
LED ATTACK

{
    echo "============================================"
    echo "  NullSec NetMapper - Network Recon Report"
    echo "============================================"
    echo ""
    echo "Scan Time:    $(date)"
    echo "Scanner IP:   $MY_IP"
    echo "Subnet:       $SUBNET"
    echo "Gateway:      $GATEWAY"
    echo ""

    # Phase 1: ARP Discovery
    echo "============================================"
    echo "  Phase 1: Host Discovery (ARP)"
    echo "============================================"

    # Use arping if nmap not available
    if command -v nmap > /dev/null 2>&1; then
        nmap -sn $SUBNET -oG - 2>/dev/null | grep "Up" | awk '{print $2}' > /tmp/hosts.txt
        HOST_COUNT=$(wc -l < /tmp/hosts.txt)
        echo "Discovered $HOST_COUNT live hosts:"
        echo ""
        cat /tmp/hosts.txt | while read host; do
            # Try to get MAC and hostname
            MAC=$(arp -n $host 2>/dev/null | grep -v incomplete | awk '{print $4}' | head -1)
            echo "  $host  ($MAC)"
        done
    else
        # Fallback: ARP scan without nmap
        for i in $(seq 1 254); do
            TARGET=$(echo $MY_IP | cut -d. -f1-3).$i
            ping -c 1 -W 1 $TARGET > /dev/null 2>&1 &
        done
        wait
        arp -n | grep -v incomplete | grep -v Address | awk '{print $1}' > /tmp/hosts.txt
        HOST_COUNT=$(wc -l < /tmp/hosts.txt)
        echo "Discovered $HOST_COUNT live hosts:"
        arp -n | grep -v incomplete | grep -v Address
    fi
    echo ""

    # Phase 2: Port Scanning
    echo "============================================"
    echo "  Phase 2: Port Scan (Top $TOP_PORTS)"
    echo "============================================"
    echo ""

    if command -v nmap > /dev/null 2>&1; then
        cat /tmp/hosts.txt | while read host; do
            echo "--- $host ---"
            timeout $SCAN_TIMEOUT nmap -sS --top-ports $TOP_PORTS -T4 --open $host 2>/dev/null | \
                grep -E "^[0-9]+/(tcp|udp)" || echo "  No open ports found"
            echo ""
        done
    else
        # Fallback: bash port scan
        COMMON_PORTS="21 22 23 25 53 80 110 135 139 143 443 445 993 995 1433 3306 3389 5432 5900 8080 8443"
        cat /tmp/hosts.txt | while read host; do
            echo "--- $host ---"
            for port in $COMMON_PORTS; do
                (echo > /dev/tcp/$host/$port) 2>/dev/null && echo "  $port/tcp  open"
            done
            echo ""
        done
    fi

    # Phase 3: Gateway Analysis
    echo "============================================"
    echo "  Phase 3: Gateway/Router Analysis"
    echo "============================================"
    echo ""

    if [ -n "$GATEWAY" ]; then
        echo "Gateway: $GATEWAY"
        if command -v nmap > /dev/null 2>&1; then
            nmap -sV --top-ports 20 -T4 $GATEWAY 2>/dev/null | grep -E "^[0-9]+/(tcp|udp)|Running:|Device type:|OS"
        fi
        echo ""
        echo "Traceroute:"
        traceroute -m 5 -w 2 8.8.8.8 2>/dev/null || echo "  traceroute not available"
    fi
    echo ""

    # Phase 4: Network Services
    echo "============================================"
    echo "  Phase 4: Interesting Services"
    echo "============================================"
    echo ""

    echo "DNS Servers:"
    cat /etc/resolv.conf 2>/dev/null | grep nameserver
    echo ""

    echo "DHCP Info:"
    cat /tmp/dhcp.leases 2>/dev/null || echo "  No DHCP lease info available"
    echo ""

    echo "ARP Table:"
    arp -n 2>/dev/null
    echo ""

    echo "Routing Table:"
    ip route 2>/dev/null || route -n 2>/dev/null
    echo ""

    # Phase 5: Traffic Capture (brief)
    echo "============================================"
    echo "  Phase 5: Brief Traffic Sample (10s)"
    echo "============================================"
    echo ""

    if command -v tcpdump > /dev/null 2>&1; then
        timeout 10 tcpdump -i eth0 -c 50 -nn -q 2>/dev/null | head -50
    else
        echo "  tcpdump not available"
    fi

    echo ""
    echo "============================================"
    echo "  Scan Complete: $(date)"
    echo "============================================"
} > "$LOOT_FILE" 2>&1

# Cleanup
rm -f /tmp/hosts.txt

LED FINISH
