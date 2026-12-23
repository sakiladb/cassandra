# Apache Cassandra with the Sakila sample database baked in.

# The Cassandra release series to build, such as 5.0 or 4.1.
ARG CASSANDRA_VERSION=5.0

# Load the data on the build machine's own architecture, because the JVM is slow and
# unreliable under emulation. Cassandra's data files are the same on every architecture.
FROM --platform=$BUILDPLATFORM cassandra:${CASSANDRA_VERSION} AS builder
ARG CASSANDRA_VERSION
ENV CASSANDRA_RELEASE=${CASSANDRA_VERSION}
COPY tools/bake.sh schema.cql counts.txt /staging/
COPY data /staging/data
# Require a password, and use a single token, because this is a one-node database. The
# entrypoint edits cassandra.yaml when it starts, so keep a copy from before that.
RUN set -eu; yaml=/etc/cassandra/cassandra.yaml; \
    sed -i \
        -e "s/^authenticator: .*/authenticator: PasswordAuthenticator/" \
        -e "s/^authorizer: .*/authorizer: CassandraAuthorizer/" \
        -e "s/^cluster_name: .*/cluster_name: sakila/" \
        -e "s/^num_tokens: .*/num_tokens: 1/" \
        "$yaml"; \
    [ "$(grep -cE "^(authenticator: Password|authorizer: Cassandra|cluster_name: sakila|num_tokens: 1$)" "$yaml")" = 4 ]; \
    cp "$yaml" /staging/
# /var/lib/cassandra is a VOLUME in the base image, so what a RUN writes there is
# discarded. Copy it out in the same step.
RUN bash /staging/bake.sh && cp -a /var/lib/cassandra /baked \
    && ls /baked/data/sakila/actor-*/*Data.db

FROM cassandra:${CASSANDRA_VERSION}
COPY --from=builder --chown=cassandra:cassandra /staging/cassandra.yaml /etc/cassandra/cassandra.yaml
COPY --from=builder --chown=cassandra:cassandra /baked /var/lib/cassandra
# A small heap, and none of the waiting that a node joining a cluster does.
ENV MAX_HEAP_SIZE=1G \
    HEAP_NEWSIZE=200M \
    JVM_EXTRA_OPTS=-Dcassandra.skip_wait_for_gossip_to_settle=0
EXPOSE 9042
HEALTHCHECK --interval=5s --timeout=10s --start-period=60s --retries=12 \
    CMD cqlsh -u sakila -p p_ssW0rd -e 'SELECT actor_id FROM sakila.actor WHERE actor_id = 1' || exit 1
