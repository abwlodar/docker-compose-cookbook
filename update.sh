#!/bin/bash

failed=()

# only stacks that are currently running get pulled and recreated. a stack that
# was taken down on purpose (`docker compose down`) stays down: this script
# used to bring every directory up, including ones switched off to save power.
# to update a stopped stack, run `docker compose pull && docker compose up -d`
# in its directory by hand.
for dir in */; do
    [ ! -f "$dir/docker-compose.yml" ] && continue
    cd "$dir"
    if [ -z "$(docker compose ps -q)" ]; then
        echo "--- $dir (not running, skipped) ---"
        cd ..
        continue
    fi
    echo "--- $dir ---"
    # one failed pull (private registry, rate limit) must not stop the rest
    if docker compose pull && docker compose up -d; then :; else failed+=("$dir"); fi
    cd ..
done

if [ ${#failed[@]} -gt 0 ]; then
    echo "failed: ${failed[*]}"
    exit 1
fi
echo "done"
