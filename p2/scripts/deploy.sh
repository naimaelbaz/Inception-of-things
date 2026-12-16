#!/bin/bash

echo "---------------------Deploying Apps-------------------------"
sudo k3s kubectl apply -f /vagrant/confs/app1.yaml
sudo k3s kubectl apply -f /vagrant/confs/app2.yaml
sudo k3s kubectl apply -f /vagrant/confs/app3.yaml
sudo k3s kubectl apply -f /vagrant/confs/ingress.yaml

echo "---------------------Waiting for pods to be ready-------------------------"
sleep 90
