#!/usr/bin/env bash
# Prints the commit a pull request's diff-scoped ratchets (oxlint warnings, code health,
# ruff/ty) and supply-chain scans compare HEAD with. Run from a pull request's merge checkout.
#
# Normally that is HEAD^1: the base branch tip merged into HEAD. This fork syncs
# NousResearch/hermes-agent into its branches by pull request, and for such a PR HEAD^1..HEAD
# is all of upstream's history since the last sync, so the ratchets would judge upstream's own
# code. When HEAD brings in upstream commits the base branch lacks, the comparison point is
# HEAD's merge-base with upstream main instead: only the fork's changes on top of upstream.
# Any other PR keeps HEAD^1. A failed upstream fetch also keeps HEAD^1 (the stricter answer).
set -euo pipefail

UPSTREAM_URL=https://github.com/NousResearch/hermes-agent.git
REMOTE=hermes-upstream

base=$(git rev-parse HEAD^1)

# A shallow checkout cannot compute a merge-base. Commits and trees only: the ratchets read the
# few base blobs they need on demand from the promisor remote.
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
    git fetch --quiet --no-tags --filter=blob:none --unshallow origin >&2
fi
git remote get-url "$REMOTE" >/dev/null 2>&1 || git remote add "$REMOTE" "$UPSTREAM_URL"
if git fetch --quiet --no-tags --filter=blob:none "$REMOTE" main >&2; then
    upstream=$(git merge-base HEAD "refs/remotes/$REMOTE/main" || true)
    if [ -n "$upstream" ] && ! git merge-base --is-ancestor "$upstream" "$base"; then
        echo "upstream sync: comparing with upstream merge-base ${upstream:0:12}, not HEAD^1 ${base:0:12}" >&2
        base=$upstream
    fi
else
    echo "::warning::could not fetch $UPSTREAM_URL; the ratchets compare with HEAD^1" >&2
fi
echo "$base"
