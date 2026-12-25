#!/usr/bin/env python3

"""
Update Ansible inventory with IPs from OpenStack Heat stack
"""

import subprocess
import sys
import json
import os
from pathlib import Path

# Configuration
STACK_NAME = "kubernetes-cluster-sirine"
INVENTORY_PATH = "inventory/host.ini"

def run_command(cmd):
    """Run shell command and return output"""
    try:
        result = subprocess.run(
            cmd,
            shell=True,
            capture_output=True,
            text=True,
            check=True
        )
        return result.stdout.strip()
    except subprocess.CalledProcessError as e:
        print(f"Error running command: {cmd}")
        print(f"Error: {e.stderr}")
        sys.exit(1)

def get_stack_outputs():
    """Get IP addresses from Heat stack outputs"""
    print("Fetching IP addresses from Heat stack...")
    
    # Get master IP
    master_ip = run_command(
        f"openstack stack output show {STACK_NAME} master_sirine_ip -f value -c output_value"
    )
    
    # Get worker1 IP (alaa)
    worker1_ip = run_command(
        f"openstack stack output show {STACK_NAME} worker_nawel_ip -f value -c output_value"
    )
    
    # Get worker2 IP (nawel)
    worker2_ip = run_command(
        f"openstack stack output show {STACK_NAME} worker_alaa_ip -f value -c output_value"
    )
    
    print(f"  Master IP: {master_ip}")
    print(f"  Worker1 IP (nawel): {worker1_ip}")
    print(f"  Worker2 IP (alaa): {worker2_ip}")
    
    return {
        'master': master_ip,
        'worker1': worker1_ip,
        'worker2': worker2_ip
    }

def update_inventory(ips):
    """Update the inventory file with new IPs"""
    inventory_file = Path(INVENTORY_PATH)
    
    if not inventory_file.exists():
        print(f"Error: Inventory file not found: {INVENTORY_PATH}")
        sys.exit(1)
    
    print(f"\nUpdating inventory file: {INVENTORY_PATH}")
    
    # Read current inventory
    with open(inventory_file, 'r') as f:
        lines = f.readlines()
    
    # Update IPs in the inventory
    new_lines = []
    for line in lines:
        if line.strip().startswith('k8s-master'):
            new_lines.append(f"k8s-master ansible_host={ips['master']}\n")
            print(f"  Updated k8s-master: {ips['master']}")
        elif line.strip().startswith('k8s-worker1'):
            new_lines.append(f"k8s-worker1 ansible_host={ips['worker1']}\n")
            print(f"  Updated k8s-worker1: {ips['worker1']}")
        elif line.strip().startswith('k8s-worker2'):
            new_lines.append(f"k8s-worker2 ansible_host={ips['worker2']}\n")
            print(f"  Updated k8s-worker2: {ips['worker2']}")
        else:
            new_lines.append(line)
    
    # Write updated inventory
    with open(inventory_file, 'w') as f:
        f.writelines(new_lines)
    
    print("\n✓ Inventory file updated successfully!")

def backup_inventory():
    """Create a backup of the inventory file"""
    inventory_file = Path(INVENTORY_PATH)
    if inventory_file.exists():
        backup_file = inventory_file.with_suffix('.ini.backup')
        import shutil
        shutil.copy2(inventory_file, backup_file)
        print(f"Backup created: {backup_file}")

def main():
    print("=" * 60)
    print("Ansible Inventory Updater")
    print("=" * 60)
    print()
    
    # Create backup
    backup_inventory()
    
    # Get IPs from Heat stack
    ips = get_stack_outputs()
    
    # Update inventory
    update_inventory(ips)
    
    print("\n" + "=" * 60)
    print("Done!")
    print("=" * 60)

if __name__ == "__main__":
    main()


