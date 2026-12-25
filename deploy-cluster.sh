#!/bin/bash

#############################################################
# Kubernetes Cluster Deployment Orchestration Script
# This script:
# 1. Creates OpenStack Heat stack with 3 instances (dynamic IPs)
# 2. Waits for stack creation to complete
# 3. Updates inventory/host.ini with the new IPs
# 4. Runs site.yml Ansible playbook
# 5. Runs monitoring.yml Ansible playbook
#
# Run this from: ~/k8s-ansible/
#############################################################

set -e  # Exit on any error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
STACK_NAME="kubernetes-clusterr"
HEAT_TEMPLATE="kubernetes-cluster-heat.yaml"
SITE_PLAYBOOK="site.yml"
MONITORING_PLAYBOOK="monitoring.yml"
INVENTORY_FILE="inventory/hosts.ini"
UPDATE_INVENTORY_SCRIPT="update-inventory.py"

# Log function
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_step() {
    echo ""
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}========================================${NC}"
}

# Check if running from correct directory
check_working_directory() {
    if [ ! -d "inventory" ] || [ ! -f "$SITE_PLAYBOOK" ] || [ ! -f "$MONITORING_PLAYBOOK" ]; then
        log_error "This script must be run from ~/k8s-ansible/ directory"
        log_error "Current directory: $(pwd)"
        log_error "Please run: cd ~/k8s-ansible && ./deploy-cluster.sh"
        exit 1
    fi
    log_success "Running from correct directory: $(pwd)"
}

# Check if required files exist
check_prerequisites() {
    log_step "STEP 1: Checking Prerequisites"
    
    check_working_directory
    
    if [ ! -f "$HEAT_TEMPLATE" ]; then
        log_error "Heat template not found: $HEAT_TEMPLATE"
        log_error "Make sure the file is in the current directory"
        exit 1
    fi
    
    if [ ! -f "$UPDATE_INVENTORY_SCRIPT" ]; then
        log_error "Inventory update script not found: $UPDATE_INVENTORY_SCRIPT"
        exit 1
    fi
    
    if [ ! -f "$INVENTORY_FILE" ]; then
        log_error "Inventory file not found: $INVENTORY_FILE"
        exit 1
    fi
    
    # Check if OpenStack CLI is available
    if ! command -v openstack &> /dev/null; then
        log_error "OpenStack CLI not found. Please install python-openstackclient"
        exit 1
    fi
    
    # Check if Ansible is available
    if ! command -v ansible-playbook &> /dev/null; then
        log_error "Ansible not found. Please install ansible"
        exit 1
    fi
    
    # Check if Python3 is available
    if ! command -v python3 &> /dev/null; then
        log_error "Python3 not found. Please install python3"
        exit 1
    fi
    
    # Test OpenStack connection
    log_info "Testing OpenStack connection..."
    if ! openstack server list &> /dev/null; then
        log_error "Cannot connect to OpenStack. Please source your OpenStack RC file"
        log_error "Example: source ~/openrc.sh"
        exit 1
    fi
    
    log_success "All prerequisites checked ✓"
}

# Create Heat stack
create_heat_stack() {
    log_step "STEP 2: Creating Heat Stack"
    
    # Check if stack already exists
    if openstack stack show "$STACK_NAME" &> /dev/null; then
        log_warning "Stack $STACK_NAME already exists"
        read -p "Do you want to delete and recreate it? (yes/no): " response
        if [ "$response" = "yes" ]; then
            log_info "Deleting existing stack..."
            openstack stack delete --yes --wait "$STACK_NAME"
            log_success "Stack deleted"
        else
            log_info "Using existing stack"
            return 0
        fi
    fi
    
    # Create the stack
    log_info "Creating stack: $STACK_NAME"
    log_info "This will create 3 instances with dynamic IPs from provider network..."
    
    openstack stack create \
        -t "$HEAT_TEMPLATE" \
        --wait \
        "$STACK_NAME"
    
    if [ $? -eq 0 ]; then
        log_success "Heat stack created successfully ✓"
    else
        log_error "Failed to create Heat stack"
        exit 1
    fi
}

# Wait for stack to be ready
wait_for_stack() {
    log_step "STEP 3: Waiting for Stack to Complete"
    
    local max_attempts=60
    local attempt=0
    
    while [ $attempt -lt $max_attempts ]; do
        status=$(openstack stack show "$STACK_NAME" -f value -c stack_status 2>/dev/null)
        
        if [ "$status" = "CREATE_COMPLETE" ]; then
            log_success "Stack is ready! ✓"
            return 0
        elif [ "$status" = "CREATE_FAILED" ]; then
            log_error "Stack creation failed!"
            openstack stack show "$STACK_NAME"
            openstack stack failures list "$STACK_NAME"
            exit 1
        fi
        
        echo -n "."
        sleep 5
        ((attempt++))
    done
    
    log_error "Timeout waiting for stack to be ready"
    exit 1
}

# Display stack outputs and get IPs
show_stack_info() {
    log_step "STEP 4: Stack Information"
    
    log_info "Retrieving instance IPs from Heat stack..."
    echo ""
    
    # Get IPs from stack outputs
    MASTER_IP=$(openstack stack output show "$STACK_NAME" master_sirine_ip -f value -c output_value)
    WORKER1_IP=$(openstack stack output show "$STACK_NAME" worker_nawel_ip -f value -c output_value)
    WORKER2_IP=$(openstack stack output show "$STACK_NAME" worker_alaa_ip -f value -c output_value)
    
    echo "┌────────────────────────────────────────┐"
    echo "│        Instance IP Addresses           │"
    echo "├────────────────────────────────────────┤"
    echo "│ master-sirine:  $MASTER_IP          │"
    echo "│ worker-nawel:   $WORKER1_IP          │"
    echo "│ worker-alaa:    $WORKER2_IP          │"
    echo "└────────────────────────────────────────┘"
    echo ""
}

# Update Ansible inventory with new IPs
update_inventory() {
    log_step "STEP 5: Updating Ansible Inventory"
    
    log_info "Running inventory update script..."
    python3 "$UPDATE_INVENTORY_SCRIPT"
    
    if [ $? -eq 0 ]; then
        log_success "Inventory updated successfully ✓"
        echo ""
        log_info "Updated inventory file:"
        cat "$INVENTORY_FILE"
        echo ""
    else
        log_error "Failed to update inventory"
        exit 1
    fi
}

# Wait for instances to be SSH-ready
wait_for_ssh() {
    log_step "STEP 6: Waiting for SSH Connectivity"
    
    log_info "Waiting for instances to be SSH-ready..."
    
    local ips=("$MASTER_IP" "$WORKER1_IP" "$WORKER2_IP")
    local names=("master-sirine" "worker-nawel" "worker-alaa")
    
    for i in "${!ips[@]}"; do
        local ip="${ips[$i]}"
        local name="${names[$i]}"
        log_info "Checking SSH connectivity to $name ($ip)..."
        
        local max_attempts=30
        local attempt=0
        
        while [ $attempt -lt $max_attempts ]; do
            if ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o BatchMode=yes ubuntu@"$ip" exit 2>/dev/null; then
                log_success "$name is SSH-ready ✓"
                break
            fi
            
            echo -n "."
            sleep 10
            ((attempt++))
            
            if [ $attempt -eq $max_attempts ]; then
                log_warning "$name is not SSH-ready after ${max_attempts} attempts"
                log_warning "Continuing anyway - Ansible will retry..."
            fi
        done
    done
    
    log_info "Waiting additional 30 seconds for cloud-init to complete..."
    sleep 30
    log_success "SSH connectivity check completed ✓"
}

# Test Ansible connectivity
test_ansible_connectivity() {
    log_step "STEP 7: Testing Ansible Connectivity"
    
    log_info "Testing Ansible ping to all hosts..."
    if ansible -i "$INVENTORY_FILE" all -m ping; then
        log_success "All hosts are reachable via Ansible ✓"
    else
        log_warning "Some hosts are not reachable. Playbooks may fail."
        read -p "Do you want to continue anyway? (yes/no): " response
        if [ "$response" != "yes" ]; then
            log_error "Deployment cancelled by user"
            exit 1
        fi
    fi
}

# Run site.yml playbook
run_site_playbook() {
    log_step "STEP 8: Running site.yml Playbook"
    
    log_info "Starting Kubernetes cluster deployment..."
    echo ""
    echo "========================================"
    
    if ansible-playbook -i "$INVENTORY_FILE" "$SITE_PLAYBOOK"; then
        echo "========================================"
        echo ""
        log_success "site.yml playbook completed successfully ✓"
    else
        echo "========================================"
        echo ""
        log_error "site.yml playbook failed"
        log_error "Check the Ansible output above for errors"
        exit 1
    fi
}

# Run monitoring.yml playbook
run_monitoring_playbook() {
    log_step "STEP 9: Running monitoring.yml Playbook"
    
    log_info "Deploying monitoring stack..."
    echo ""
    echo "========================================"
    
    if ansible-playbook -i "$INVENTORY_FILE" "$MONITORING_PLAYBOOK"; then
        echo "========================================"
        echo ""
        log_success "monitoring.yml playbook completed successfully ✓"
    else
        echo "========================================"
        echo ""
        log_error "monitoring.yml playbook failed"
        log_error "Check the Ansible output above for errors"
        exit 1
    fi
}

# Display final summary
show_summary() {
    log_step "DEPLOYMENT COMPLETE! 🎉"
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║       Kubernetes Cluster Successfully Deployed!           ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo ""
    echo "📍 Cluster Information:"
    echo "   Master Node:  $MASTER_IP (master-sirine)"
    echo "   Worker Node:  $WORKER1_IP (worker-nawel)"
    echo "   Worker Node:  $WORKER2_IP (worker-alaa)"
    echo ""
    echo "🔗 Access your cluster:"
    echo "   ssh ubuntu@$MASTER_IP"
    echo ""
    echo "📊 Check cluster status:"
    echo "   ssh ubuntu@$MASTER_IP 'kubectl get nodes'"
    echo "   ssh ubuntu@$MASTER_IP 'kubectl get pods --all-namespaces'"
    echo ""
    echo "🛠️  Useful commands:"
    echo "   View stack:    openstack stack show $STACK_NAME"
    echo "   Stack events:  openstack stack event list $STACK_NAME"
    echo "   Delete stack:  openstack stack delete $STACK_NAME"
    echo "   Re-run setup:  ansible-playbook -i $INVENTORY_FILE site.yml"
    echo ""
    echo "📁 Files updated:"
    echo "   ✓ $INVENTORY_FILE (backup: ${INVENTORY_FILE}.backup)"
    echo ""
}

# Main execution
main() {
    clear
    echo ""
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║   Kubernetes Cluster Deployment with OpenStack Heat       ║"
    echo "║                  and Ansible Automation                    ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo ""
    
    # Step 1: Check prerequisites
    check_prerequisites
    
    # Step 2: Create Heat stack
    create_heat_stack
    
    # Step 3: Wait for stack to be ready
    wait_for_stack
    
    # Step 4: Show stack information
    show_stack_info
    
    # Step 5: Update inventory with new IPs
    update_inventory
    
    # Step 6: Wait for SSH to be ready
    wait_for_ssh
    
    # Step 7: Test Ansible connectivity
    test_ansible_connectivity
    
    # Step 8: Run site.yml playbook
    run_site_playbook
    
    # Step 9: Run monitoring.yml playbook
    run_monitoring_playbook
    
    # Show final summary
    show_summary
}

# Trap errors and show helpful message
trap 'log_error "Deployment failed at line $LINENO. Check the output above for errors."' ERR

# Run main function
main

