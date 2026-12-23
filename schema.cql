-- Sakila for Apache Cassandra.
--
-- Tables and columns match the other sakiladb images. Cassandra has no joins,
-- foreign keys or views over several tables, so the seven Sakila views are
-- left out. Each table is keyed for the query it would serve:
--
--   film_actor     one partition per actor, the films clustered in it
--   film_category  one partition per film
--   payment        one partition per customer, the newest payment first
--
-- Every other table has a single-column partition key.

CREATE KEYSPACE sakila WITH replication = {'class': 'SimpleStrategy', 'replication_factor': 1};
USE sakila;

CREATE TABLE actor (
    actor_id int PRIMARY KEY,
    first_name text,
    last_name text,
    last_update timestamp
);

CREATE TABLE country (
    country_id int PRIMARY KEY,
    country text,
    last_update timestamp
);

CREATE TABLE city (
    city_id int PRIMARY KEY,
    city text,
    country_id int,
    last_update timestamp
);

CREATE TABLE address (
    address_id int PRIMARY KEY,
    address text,
    address2 text,
    district text,
    city_id int,
    postal_code text,
    phone text,
    last_update timestamp
);

CREATE TABLE category (
    category_id int PRIMARY KEY,
    name text,
    last_update timestamp
);

CREATE TABLE language (
    language_id int PRIMARY KEY,
    name text,
    last_update timestamp
);

CREATE TABLE film (
    film_id int PRIMARY KEY,
    title text,
    description text,
    release_year int,
    language_id int,
    original_language_id int,
    rental_duration int,
    rental_rate decimal,
    length int,
    replacement_cost decimal,
    rating text,
    special_features set<text>,
    last_update timestamp
);

CREATE TABLE film_actor (
    actor_id int,
    film_id int,
    last_update timestamp,
    PRIMARY KEY (actor_id, film_id)
);

CREATE TABLE film_category (
    film_id int,
    category_id int,
    last_update timestamp,
    PRIMARY KEY (film_id, category_id)
);

CREATE TABLE film_text (
    film_id int PRIMARY KEY,
    title text,
    description text
);

CREATE TABLE store (
    store_id int PRIMARY KEY,
    manager_staff_id int,
    address_id int,
    last_update timestamp
);

CREATE TABLE staff (
    staff_id int PRIMARY KEY,
    first_name text,
    last_name text,
    address_id int,
    picture blob,
    email text,
    store_id int,
    active boolean,
    username text,
    password text,
    last_update timestamp
);

CREATE TABLE customer (
    customer_id int PRIMARY KEY,
    store_id int,
    first_name text,
    last_name text,
    email text,
    address_id int,
    active boolean,
    create_date timestamp,
    last_update timestamp
);
CREATE INDEX customer_last_name_idx ON customer (last_name);

CREATE TABLE inventory (
    inventory_id int PRIMARY KEY,
    film_id int,
    store_id int,
    last_update timestamp
);

CREATE TABLE rental (
    rental_id int PRIMARY KEY,
    rental_date timestamp,
    inventory_id int,
    customer_id int,
    return_date timestamp,
    staff_id int,
    last_update timestamp
);

CREATE TABLE payment (
    customer_id int,
    payment_date timestamp,
    payment_id int,
    staff_id int,
    rental_id int,
    amount decimal,
    last_update timestamp,
    PRIMARY KEY (customer_id, payment_date, payment_id)
) WITH CLUSTERING ORDER BY (payment_date DESC, payment_id ASC);
