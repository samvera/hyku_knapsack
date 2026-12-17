#!/bin/sh
set -e

wings_enabled() {
  case "$(echo "$HYRAX_SKIP_WINGS" | tr '[:upper:]' '[:lower:]')" in
    ''|0|f|false|off) return 0 ;;
    *) return 1 ;;
  esac
}

dir=$(dirname "$0")
"$dir/service-wait.sh" "$DB_HOST:$DB_PORT"
if wings_enabled && [ -n "$FCREPO_HOST" ] && [ "$FCREPO_HOST" != NO_FCREPO_HOST_DEFINED ]; then
  "$dir/service-wait.sh" "$FCREPO_HOST:$FCREPO_PORT"
fi
"$dir/service-wait.sh" "$SOLR_HOST:$SOLR_PORT"

if ! bundle exec rails db:abort_if_pending_migrations; then
  bundle exec rails db:create
  bundle exec rails db:migrate
  bundle exec rails db:seed
fi

echo 'all migrations have been run'
