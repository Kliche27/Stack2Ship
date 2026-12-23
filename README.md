# TunisiaHub: Kubernetes on OpenStack

Automated deployment of the TunisiaHub application on a Kubernetes cluster running on a private OpenStack cloud. OpenStack Heat creates the instances, Ansible configures the cluster and deploys the application, Prometheus and Grafana monitor it, and ngrok exposes it publicly.

## Architecture

**OpenStack cloud (7 VMs):** 1 controller, 4 compute, 2 storage.

**Kubernetes cluster (3 instances created by Heat):**

| Instance | Role |
|---|---|
| master-sirine | Control plane |
| worker-alaa | Worker |
| worker-nawel | Worker |

```mermaid
flowchart LR
    U[User] --> N[ngrok] --> M[MetalLB] --> I[NGINX Ingress]
    I --> F[Angular frontend]
    I --> B[Spring Boot backend]
    B --> DB[(MySQL StatefulSet)]
```

The application also includes an AI service.

## Tech stack

OpenStack Heat, Ansible, kubeadm, containerd, Calico, MetalLB, NGINX Ingress, Angular, Spring Boot, MySQL, Prometheus, Grafana, ngrok

## Prerequisites

- A machine with `python-openstackclient` (including the Heat plugin, `python-heatclient`), Ansible and Python 3
- Your OpenStack RC file
- An OpenStack key pair named `mykey`, with its private key at `~/.ssh/mykey`
- An image named `Ubuntu-22.04` and a flavor named `my-medium-flavor`
- A `provider` network and a security group allowing SSH and the cluster traffic
- An ngrok account

The security group ID and compute host names in `kubernetes-cluster-heat.yaml` are specific to our environment. Change them for yours.

## Deployment

```bash
source ~/openrc.sh
chmod +x deploy-cluster.sh manage-stack.sh
./deploy-cluster.sh
```

The script creates the Heat stack, writes the instance IPs to `inventory/hosts.ini`, waits for SSH, then runs `site.yml` and `monitoring.yml`.

### Step by step

```bash
openstack stack create -t kubernetes-cluster-heat.yaml --wait kubernetes-cluster-sirine
python3 update-inventory.py
ansible all -m ping
ansible-playbook site.yml
ansible-playbook monitoring.yml
```

## Verification

```bash
./manage-stack.sh ssh-master
kubectl get nodes
kubectl get pods -A
kubectl get svc,ingress -A
kubectl get hpa -A
```

## Stack management

```bash
./manage-stack.sh status    # stack status
./manage-stack.sh ips       # instance IPs
./manage-stack.sh failures  # troubleshoot
./manage-stack.sh delete    # delete the stack
```

## Author

**Klich Alaeddine**, engineering student at CY Tech
