#!/bin/sh
# Set the egress rules of one network namespace, then stay alive so that the
# browser container can join it (docker run --network container:<this one>).
#
# Allowed: loopback, replies, DNS to the resolvers this container was given,
# and every public IPv4 address.
# Rejected: private, carrier-grade NAT, link-local (cloud metadata), reserved,
# documentation and multicast ranges, and all IPv6.
#
# Needs: iptables, and the NET_ADMIN and NET_RAW capabilities.
# The browser container gets neither, so it cannot change these rules.
# Exit codes: 1 when a rule cannot be set. It does not exit on success.
set -eu

DENY4="0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 169.254.0.0/16 172.16.0.0/12
192.0.0.0/24 192.0.2.0/24 192.88.99.0/24 192.168.0.0/16 198.18.0.0/15
198.51.100.0/24 203.0.113.0/24 224.0.0.0/4 240.0.0.0/4"
RESOLV="${EGRESS_RESOLV_CONF:-/etc/resolv.conf}"

iptables -F OUTPUT
iptables -A OUTPUT -o lo -j ACCEPT
iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# DNS must be allowed before the ranges are rejected: a resolver often has a
# private address. Only port 53 of that one address is opened.
while read -r key ns _; do
    [ "$key" = nameserver ] || continue
    case "$ns" in
        *:*) continue ;;
    esac
    iptables -A OUTPUT -p udp -d "$ns" --dport 53 -j ACCEPT
    iptables -A OUTPUT -p tcp -d "$ns" --dport 53 -j ACCEPT
done < "$RESOLV"

for net in $DENY4; do
    iptables -A OUTPUT -d "$net" -j REJECT
done

# IPv6 has no rule set of its own here, so it is closed completely.
# A kernel without IPv6 has nothing to close; an error there is not a failure.
if ip6tables -F OUTPUT 2>/dev/null; then
    ip6tables -A OUTPUT -o lo -j ACCEPT
    ip6tables -A OUTPUT -j REJECT
fi

echo "egress rules set"
if [ "${EGRESS_NO_WAIT:-0}" = 1 ]; then
    exit 0
fi
exec sleep infinity
