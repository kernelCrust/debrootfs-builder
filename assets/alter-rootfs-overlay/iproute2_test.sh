#!/bin/sh
set -e

ip link add br_test type bridge
ip link add veth_host type veth peer name veth_cont
ip link set veth_host master br_test
ip link set br_test up
ip link set veth_host up
ip link set veth_cont up
ip addr add 10.99.0.1/24 dev br_test
ip -br link show br_test veth_host veth_cont
ip link del veth_host
ip link del br_test
echo "2. VETH & BRIDGE OK"

