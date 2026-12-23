#!/usr/bin/env bash
# Export the SQLite Sakila database to the CSV files in data/, in the form that
# cqlsh COPY FROM reads. A NULL is written as <null>, so that it stays distinct from
# an empty string.
#
# Usage: tools/export.sh path/to/sakila.db
set -euo pipefail

db=${1:?usage: tools/export.sh path/to/sakila.db}
[ -f "$db" ] || { echo "no such file: $db" >&2; exit 1; }
# Make the path absolute, because it is relative to the caller's directory.
db="$(cd "$(dirname "$db")" && pwd)/$(basename "$db")"
cd "$(dirname "$0")/.."

# Write each table here first, so that a failed query leaves data/ as it was.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

export_table() {
    local tbl=$1 cols=$2 select=${3:-$2}
    {
        echo "${cols//, /,}"
        sqlite3 -csv -newline $'\n' -nullvalue '<null>' "$db" "SELECT $select FROM $tbl ORDER BY 1, 2"
    } > "$tmp"
    cat "$tmp" > "data/$tbl.csv"
    printf '%-14s %s\n' "$tbl" "$(sqlite3 "$db" "SELECT count(*) FROM $tbl")"
}

# CQL writes a set as {'a', 'b'}.
features="CASE WHEN special_features IS NULL THEN NULL
    ELSE '{''' || replace(special_features, ',', ''', ''') || '''}' END"
bool() { echo "CASE $1 WHEN 1 THEN 'true' ELSE 'false' END"; }

mkdir -p data
export_table actor "actor_id, first_name, last_name, last_update"
export_table country "country_id, country, last_update"
export_table city "city_id, city, country_id, last_update"
export_table address "address_id, address, address2, district, city_id, postal_code, phone, last_update"
export_table category "category_id, name, last_update"
export_table language "language_id, name, last_update"
export_table film "film_id, title, description, release_year, language_id, original_language_id, rental_duration, rental_rate, length, replacement_cost, rating, special_features, last_update" \
    "film_id, title, description, release_year, language_id, original_language_id, rental_duration, printf('%.2f', rental_rate), length, printf('%.2f', replacement_cost), rating, $features, last_update"
export_table film_actor "actor_id, film_id, last_update"
export_table film_category "film_id, category_id, last_update"
export_table film_text "film_id, title, description"
export_table store "store_id, manager_staff_id, address_id, last_update"
export_table staff "staff_id, first_name, last_name, address_id, email, store_id, active, username, password, last_update" \
    "staff_id, first_name, last_name, address_id, email, store_id, $(bool active), username, password, last_update"
export_table customer "customer_id, store_id, first_name, last_name, email, address_id, active, create_date, last_update" \
    "customer_id, store_id, first_name, last_name, email, address_id, $(bool active), create_date, last_update"
export_table inventory "inventory_id, film_id, store_id, last_update"
export_table rental "rental_id, rental_date, inventory_id, customer_id, return_date, staff_id, last_update"
export_table payment "customer_id, payment_date, payment_id, staff_id, rental_id, amount, last_update" \
    "customer_id, payment_date, payment_id, staff_id, rental_id, printf('%.2f', amount), last_update"
