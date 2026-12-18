#!/bin/sh
#
# Waits for k3s on a freshly created server and writes its kubeconfig locally.
# Called by Terraform with SERVER (user@address), ADDRESS and KUBECONFIG set.

set -eu

# The host key changes every time the server is recreated
ssh_opts="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -o BatchMode=yes"

echo "Waiting for k3s on $SERVER ..."
tries=0
# shellcheck disable=SC2086
until ssh $ssh_opts "$SERVER" 'sudo k3s kubectl get nodes 2>/dev/null | grep -q " Ready "'; do
    tries=$((tries + 1))
    if [ "$tries" -gt 120 ]; then
        echo "k3s did not become ready in 10 minutes" >&2
        exit 1
    fi
    sleep 5
done

umask 077
# shellcheck disable=SC2086
ssh $ssh_opts "$SERVER" 'sudo cat /etc/rancher/k3s/k3s.yaml' \
    | sed -e "s/127\.0\.0\.1/$ADDRESS/" -e "s/: default$/: flea-market-server/" > "$KUBECONFIG"

echo "Wrote $KUBECONFIG"
