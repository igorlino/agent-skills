# The egress firewall of camoufox-sandbox.sh: Alpine with iptables, nothing else.
# Pinned by digest; to move to a newer Alpine, change the digest and run
# `camoufox-sandbox.sh pull`, then `camoufox-sandbox.sh check`.
FROM alpine:3.20@sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc
RUN apk add --no-cache iptables ip6tables
COPY egress.sh /egress.sh
RUN chmod 0555 /egress.sh
ENTRYPOINT ["/egress.sh"]
