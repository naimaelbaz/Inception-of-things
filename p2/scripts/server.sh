#!/bin/bash

echo "---------------------Updating system-------------------------"
sudo apt-get update -y
sudo apt-get install -y curl

echo "---------------------Installing k3s server-------------------------"
curl -sfL https://get.k3s.io | sh -s - --write-kubeconfig-mode 644 --node-ip 192.168.56.110
