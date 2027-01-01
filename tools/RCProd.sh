#!/usr/bin/env bash
# The release-candidate dry run with the production flag set (Config.Debug.PhysicsTestLive false) applied to the
# throwaway copy only: tools/RC.sh with RC_PRODUCTION=1. Same arguments as RC.sh.
RC_PRODUCTION=1 exec bash "$(dirname "$0")/RC.sh" "$@"
