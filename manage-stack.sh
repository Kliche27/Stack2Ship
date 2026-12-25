#!/bin/bash

#############################################################
# Heat Stack Management Helper Script
# Quick commands to manage your Kubernetes cluster stack
#############################################################

STACK_NAME="kubernetes-cluster-sirine"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

show_help() {
    echo "Heat Stack Management Script"
    echo ""
    echo "Usage: $0 [command]"
    echo ""
    echo "Commands:"
    echo "  status      - Show stack status and details"
    echo "  ips         - Show all instance IP addresses"
    echo "  list        - List all resources in the stack"
    echo "  outputs     - Show stack outputs (IPs, etc.)"
    echo "  events      - Show stack events"
    echo "  failures    - Show stack failures (if any)"
    echo "  logs        - Show console logs for all instances"
    echo "  delete      - Delete the stack"
    echo "  validate    - Validate the Heat template"
    echo "  ssh-master  - SSH into master node"
    echo "  ssh-worker1 - SSH into worker-nawel node"
    echo "  ssh-worker2 - SSH into worker-alaa node"
    echo "  inventory   - Update Ansible inventory with current IPs"
    echo "  help        - Show this help message"
    echo ""
}

check_stack_exists() {
    if ! openstack stack show "$STACK_NAME" &> /dev/null; then
        echo -e "${RED}Error: Stack '$STACK_NAME' does not exist${NC}"
        exit 1
    fi
}

get_ips() {
    MASTER_IP=$(openstack stack output show "$STACK_NAME" master_sirine_ip -f value -c output_value 2>/dev/null)
    WORKER1_IP=$(openstack stack output show "$STACK_NAME" worker_nawel_ip -f value -c output_value 2>/dev/null)
    WORKER2_IP=$(openstack stack output show "$STACK_NAME" worker_alaa_ip -f value -c output_value 2>/dev/null)
}

status_command() {
    echo -e "${BLUE}Stack Status:${NC}"
    openstack stack show "$STACK_NAME" -f yaml
}

ips_command() {
    get_ips
    echo -e "${BLUE}Instance IP Addresses:${NC}"
    echo "┌────────────────────────────────────────┐"
    echo "│        Instance IP Addresses           │"
    echo "├────────────────────────────────────────┤"
    echo "│ master-sirine:  $MASTER_IP          │"
    echo "│ worker-nawel:   $WORKER1_IP          │"
    echo "│ worker-alaa:    $WORKER2_IP          │"
    echo "└────────────────────────────────────────┘"
}

list_command() {
    echo -e "${BLUE}Stack Resources:${NC}"
    openstack stack resource list "$STACK_NAME"
}

outputs_command() {
    echo -e "${BLUE}Stack Outputs:${NC}"
    openstack stack output list "$STACK_NAME"
    echo ""
    echo -e "${BLUE}Detailed Outputs:${NC}"
    echo "Master IP:  $(openstack stack output show "$STACK_NAME" master_sirine_ip -f value -c output_value)"
    echo "Worker1 IP: $(openstack stack output show "$STACK_NAME" worker_nawel_ip -f value -c output_value)"
    echo "Worker2 IP: $(openstack stack output show "$STACK_NAME" worker_alaa_ip -f value -c output_value)"
}

events_command() {
    echo -e "${BLUE}Stack Events:${NC}"
    openstack stack event list "$STACK_NAME" --nested-depth 2
}

failures_command() {
    echo -e "${BLUE}Stack Failures:${NC}"
    if openstack stack failures list "$STACK_NAME" 2>/dev/null; then
        echo ""
    else
        echo -e "${GREEN}No failures found${NC}"
    fi
}

logs_command() {
    echo -e "${BLUE}Console Logs:${NC}"
    echo ""
    echo -e "${YELLOW}=== Master (master-sirine) ===${NC}"
    openstack console log show master-sirine | tail -50
    echo ""
    echo -e "${YELLOW}=== Worker 1 (worker-nawel) ===${NC}"
    openstack console log show worker-nawel | tail -50
    echo ""
    echo -e "${YELLOW}=== Worker 2 (worker-alaa) ===${NC}"
    openstack console log show worker-alaa | tail -50
}

delete_command() {
    echo -e "${YELLOW}Warning: This will delete the stack and all resources${NC}"
    read -p "Are you sure you want to delete '$STACK_NAME'? (yes/no): " response
    if [ "$response" = "yes" ]; then
        echo -e "${BLUE}Deleting stack...${NC}"
        openstack stack delete --yes --wait "$STACK_NAME"
        echo -e "${GREEN}Stack deleted successfully${NC}"
    else
        echo -e "${YELLOW}Deletion cancelled${NC}"
    fi
}

validate_command() {
    echo -e "${BLUE}Validating Heat template...${NC}"
    openstack orchestration template validate -t kubernetes-cluster-heat.yaml
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Template is valid${NC}"
    else
        echo -e "${RED}Template validation failed${NC}"
    fi
}

ssh_master() {
    get_ips
    echo -e "${BLUE}Connecting to master-sirine ($MASTER_IP)...${NC}"
    ssh -i ~/.ssh/mykey ubuntu@"$MASTER_IP"
}

ssh_worker1() {
    get_ips
    echo -e "${BLUE}Connecting to worker-nawel ($WORKER1_IP)...${NC}"
    ssh -i ~/.ssh/mykey ubuntu@"$WORKER1_IP"
}

ssh_worker2() {
    get_ips
    echo -e "${BLUE}Connecting to worker-alaa ($WORKER2_IP)...${NC}"
    ssh -i ~/.ssh/mykey ubuntu@"$WORKER2_IP"
}

inventory_command() {
    echo -e "${BLUE}Updating Ansible inventory...${NC}"
    if [ -f "update-inventory.py" ]; then
        python3 update-inventory.py
    else
        echo -e "${RED}Error: update-inventory.py not found${NC}"
        echo "Please run this from the k8s-ansible directory"
        exit 1
    fi
}

# Main script logic
case "${1:-help}" in
    status)
        check_stack_exists
        status_command
        ;;
    ips)
        check_stack_exists
        ips_command
        ;;
    list)
        check_stack_exists
        list_command
        ;;
    outputs)
        check_stack_exists
        outputs_command
        ;;
    events)
        check_stack_exists
        events_command
        ;;
    failures)
        check_stack_exists
        failures_command
        ;;
    logs)
        check_stack_exists
        logs_command
        ;;
    delete)
        check_stack_exists
        delete_command
        ;;
    validate)
        validate_command
        ;;
    ssh-master)
        check_stack_exists
        ssh_master
        ;;
    ssh-worker1)
        check_stack_exists
        ssh_worker1
        ;;
    ssh-worker2)
        check_stack_exists
        ssh_worker2
        ;;
    inventory)
        check_stack_exists
        inventory_command
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}Unknown command: $1${NC}"
        echo ""
        show_help
        exit 1
        ;;
esac


