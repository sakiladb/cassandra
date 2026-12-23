#!/usr/bin/env bash
# Load Sakila into Cassandra's data directory at image build time, then restart
# Cassandra on that directory and check what it serves. Any failure fails the
# build, so that an empty or partial image is never published.
set -euo pipefail

# There is no cluster to wait for.
export JVM_EXTRA_OPTS="-Dcassandra.skip_wait_for_gossip_to_settle=0 -Dcassandra.superuser_setup_delay_ms=0"

ver=${CASSANDRA_RELEASE:?}
cql() { cqlsh "$@" 127.0.0.1; }

start() {
    docker-entrypoint.sh cassandra -f > /tmp/cassandra.log 2>&1 &
    pid=$!
    for _ in $(seq 1 150); do
        kill -0 "$pid" 2>/dev/null || { cat /tmp/cassandra.log >&2; return 1; }
        if cql -u "$1" -p "$2" -e 'SELECT release_version FROM system.local' > /tmp/ver 2>/dev/null; then
            return 0
        fi
        sleep 1
    done
    echo "cassandra not ready" >&2
    tail -50 /tmp/cassandra.log >&2
    return 1
}

stop() {
    nodetool drain
    kill "$pid"
    wait "$pid" || true # The JVM exits with 143 on SIGTERM.
}

start cassandra cassandra
grep -q " ${ver}\." /tmp/ver || { echo "want Cassandra ${ver}, got:" >&2; cat /tmp/ver >&2; exit 1; }

cql -u cassandra -p cassandra -e \
    "CREATE ROLE sakila WITH PASSWORD = 'p_ssW0rd' AND LOGIN = true AND SUPERUSER = true"
cql -u sakila -p p_ssW0rd -f /staging/schema.cql
# COPY is a cqlsh command, which ends at a newline, so it has to be on one line.
copy_opts="HEADER = true AND NULL = '<null>' AND NUMPROCESSES = 2 AND DATETIMEFORMAT = '%Y-%m-%d %H:%M:%S.%f'"
for f in /staging/data/*.csv; do
    copy="COPY $(basename "$f" .csv) ($(head -1 "$f")) FROM '$f' WITH $copy_opts;"
    if ! cql -u sakila -p p_ssW0rd -k sakila -e "$copy" > /tmp/copy 2>&1 || grep -qiE 'error|failed' /tmp/copy; then
        cat /tmp/copy >&2
        exit 1
    fi
done
cql -u sakila -p p_ssW0rd -e "DROP ROLE cassandra"
nodetool flush
nodetool compact sakila
stop

# Serve from the persisted directory, as the image will.
start sakila p_ssW0rd
for f in /staging/data/*.csv; do
    tbl=$(basename "$f" .csv)
    n=$(cql -u sakila -p p_ssW0rd --request-timeout 60 -k sakila -e "SELECT count(*) FROM $tbl" \
        | awk '/^ +[0-9]+$/ { print $1; exit }')
    echo "$tbl $n" | tee -a /tmp/counts
done
diff <(sort /staging/counts.txt) <(sort /tmp/counts) || { echo "row counts differ" >&2; exit 1; }
stop
