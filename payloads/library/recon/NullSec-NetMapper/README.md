# NullSec-NetMapper

**Author:** bad-antics (NullSec)  
**Category:** Recon  
**Target:** Any network segment  

## Description

Comprehensive automated network mapper for the Shark Jack. Performs multi-phase reconnaissance including host discovery, port scanning, gateway analysis, and brief traffic capture.

## Phases

| Phase | Description | Method |
|-------|-------------|--------|
| 1 | Host Discovery | ARP scan / ping sweep |
| 2 | Port Scan | Top 100 TCP ports per host |
| 3 | Gateway Analysis | Router service identification |
| 4 | Network Services | DNS, DHCP, ARP, routing |
| 5 | Traffic Sample | 10-second packet capture |

## LED Status

| Color | State | Meaning |
|-------|-------|---------|
| Magenta | Solid | Setup / initializing |
| Yellow | Solid | Scanning in progress |
| Green | Solid | Scan complete |
| Red | Solid | No network connection |

## Requirements

- **nmap** (recommended): `opkg update && opkg install nmap`
- Works without nmap using fallback methods (ping sweep + bash port scan)
- **tcpdump** (optional): For Phase 5 traffic capture

## Output

Loot saved to: `/root/loot/netmapper/scan_YYYYMMDD_HHMMSS.txt`

## Configuration

Edit the top of `payload.sh`:
```bash
SCAN_TIMEOUT=300  # Max scan time per host (seconds)
TOP_PORTS=100     # Number of top ports to scan
```

## Setup

1. Copy `payload.sh` to the Shark Jack's switch position directory
2. Optional: Install nmap via opkg for better results
3. Plug the Shark Jack into the target network
4. Wait for green LED = scan complete
5. Retrieve loot from `/root/loot/netmapper/`
