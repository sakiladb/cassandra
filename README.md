# sakiladb/cassandra

An [Apache Cassandra](https://cassandra.apache.org) Docker image preloaded with the
[Sakila](https://dev.mysql.com/doc/sakila/en/) sample database (by way of
[jOOQ](https://www.jooq.org/sakila)). One of the [`sakiladb`](https://github.com/sakiladb) image
family.

These images exist primarily as test fixtures for [`sq`](https://github.com/neilotoole/sq), a
command-line tool for querying SQL databases and structured data, but they are free for anyone to
use. See sq's [driver guides](https://sq.io/docs/drivers/).

Available on [Docker Hub](https://hub.docker.com/r/sakiladb/cassandra) and
[GitHub Container Registry](https://github.com/sakiladb/cassandra/pkgs/container/cassandra).

## Quick start

```shell
docker run -p 9042:9042 -d --name sakila sakiladb/cassandra:latest
```

The data is baked into the image, so there is no initialization step at startup. The container is
ready in about 10 seconds. The image declares a Docker
[`HEALTHCHECK`](https://docs.docker.com/reference/dockerfile/#healthcheck), so you can wait for it:

```shell
until [ "$(docker inspect -f '{{.State.Health.Status}}' sakila)" = healthy ]; do sleep 1; done
```

> [!TIP]
> Building or testing on GitHub Actions? Pull from GHCR (`ghcr.io/sakiladb/cassandra`). Docker Hub
> rate-limits pulls, and CI runners share IP addresses.

## Connection

| Setting  | Value       |
| -------- | ----------- |
| host     | `localhost` |
| port     | `9042`      |
| keyspace | `sakila`    |
| user     | `sakila`    |
| password | `p_ssW0rd`  |

The user is a superuser. The default `cassandra` role is removed.

With the `cqlsh` in the container:

```shell
$ docker exec sakila cqlsh -u sakila -p p_ssW0rd \
    -e "SELECT payment_date, amount FROM sakila.payment WHERE customer_id = 1 LIMIT 3"

 payment_date                    | amount
---------------------------------+--------
 2005-08-22 20:03:46.000000+0000 |   5.99
 2005-08-22 19:41:37.000000+0000 |   2.99
 2005-08-22 01:27:57.000000+0000 |   1.99
```

With [`sq`](https://sq.io/docs/install):

```shell
$ sq add 'cassandra://sakila:p_ssW0rd@localhost/sakila' --handle @sakila_cass
@sakila_cass  cassandra  sakila@localhost/sakila

$ sq '@sakila_cass.actor | where(.actor_id == 1)'
actor_id  first_name  last_name  last_update
1         PENELOPE    GUINESS    2006-02-15T04:34:33Z
```

## What's inside

The 16 tables of the Sakila sample database, with the same columns, rows and values as the rest of
the family. Each table is keyed for the query that it would serve:

| Table           | Primary key                                 |
| --------------- | ------------------------------------------- |
| `film_actor`    | `(actor_id, film_id)`                       |
| `film_category` | `(film_id, category_id)`                    |
| `payment`       | `(customer_id, payment_date, payment_id)`   |
| the other 13    | the table's id, such as `actor_id` or `film_id` |

The first column of each key is the partition key. `payment` is clustered with the newest payment
first.

## Differences from other sakila variants

- **No views.** A Cassandra view reads one table, and all seven Sakila views join several. A Cassandra
  app would store each join's result in its own table and update it on every write. The image doesn't
  include such tables, because nothing would keep them in step with the base tables.
- **No foreign keys, defaults or `NOT NULL`.** Cassandra has none of them.
- **Column order.** Cassandra lists the primary key first, then the other columns by name.
- **`film.special_features` is a `set<text>`**, as it is in MySQL.
- **Timestamps have millisecond precision.**

## Available versions

| Tag            | Cassandra | Architecture     |
| -------------- | --------- | ---------------- |
| `5`, `latest`  | 5.0       | `amd64`, `arm64` |
| `4`            | 4.1       | `amd64`, `arm64` |

Each tag has the newest Cassandra release of that major version at the time that it was built, so `5`
will move to 5.1 if there is one.

## Building

```shell
docker build --build-arg CASSANDRA_VERSION=5 -t sakiladb/cassandra:5 .
```

The build loads [`data/`](data) into the tables of [`schema.cql`](schema.cql), restarts Cassandra on
the result, and fails unless every table has the number of rows in [`counts.txt`](counts.txt).
[`tools/export.sh`](tools/export.sh) regenerates `data/` from a SQLite Sakila database.

## Releasing a new version

Releases are tag-driven, and there are no per-version branches. Pushing a tag `vMAJOR.x.y` builds
and publishes that Cassandra major version, where `x.y` counts sakiladb's own revisions: `v4.0.2`
publishes `:4`. To add a new newest version, first bump `LATEST_VERSION` in
[`docker-publish.yml`](.github/workflows/docker-publish.yml), which decides the `latest` tag, and add
the version to the build matrix there.

## License

[MIT](./LICENSE).
