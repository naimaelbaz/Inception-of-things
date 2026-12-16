#!/bin/bash

NODE_IP="192.168.56.111"
SERVER_IP="192.168.56.110"
TOKEN_FILE="/vagrant/token"

echo "---------------------Updating system-------------------------"
sudo apt-get update -y
sudo apt-get install -y curl netcat

while ! nc -z $SERVER_IP 6443; do
  echo "Waiting for k3s server to be available..."
  sleep 5
done

sleep 2

TOKEN=$(cat $TOKEN_FILE)

echo "---------------------Installing k3s agent-------------------------"
curl -sfL https://get.k3s.io | K3S_URL="https://${SERVER_IP}:6443" K3S_TOKEN="$TOKEN" sh -s - --node-ip $NODE_IP

echo "---------------------K3s worker successfully joined the cluster-------------------------"
