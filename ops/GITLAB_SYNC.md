# IMPERATHEN — GitLab coordination / safe upstream synchronization

GitHub remains canonical: https://github.com/Ullmann27/Imperathen
GitLab repository: https://gitlab.com/Ullmann27/Imperathen
This GitLab-only operations branch is intentionally separate from the game and is not mirrored back to GitHub.

## Baseline (28 November 2026)
- Before creating this operations branch: GitHub 212 branch names, GitLab 211; 211 names matched.
- Missing upstream ref: fix/aeterna-youth-armour-import-weights-20261128; commit 8d915d6af14516ab2ff375a8599a313f54497e98 was not available via GitLab commit API.
- Both main refs: e9e1bb16da02de9217e422fa013fdafdb5b80a80; README only by design.
- Verified candidate on both platforms: integration/aeterna-visual-mounted-20261128 at 8a8256a30145918739312588d70c4585768fa568. Not a release or device acceptance.
- GitLab: 16 tags, no releases, no merge requests, original import canceled. Branch name equality is not full object or LFS verification.

## Read-only audit
Run a pipeline for ops/gitlab-sync-20261128 through Build > Pipelines. The audit compares complete Git heads and tags including their object IDs, and reports missing, changed, and GitLab-only refs. It does not write repositories or consume credentials. GitLab-only operations branch is excluded from extra-ref warnings.

## Optional safe sync (not enabled)
Prefer native GitLab pull mirroring if available under Settings > Repository > Mirroring repositories (Premium/Ultimate); leave overwrite of diverged refs disabled and pipeline triggering disabled until reviewed. Do not combine with this custom sync job.
Alternative without native mirroring:
1. Protect ops/gitlab-sync-20261128 against unreviewed changes.
2. Create a dedicated project deploy key with write access only for IMPERATHEN and an expiry. Grant that key access to protected refs only if needed. Store the private key in a protected file-type CI/CD variable IMPERATHEN_SYNC_DEPLOY_KEY. Never commit or print it. Use a protected execution environment; review all other protected branch CI configurations before installing a secret.
3. Run audit, then the manual sync job; check the resulting ref report before scheduling.
4. Only after a successful manual run, create a pipeline schedule on this operations branch, e.g. 17 * * * * (hourly). Disable the schedule to stop syncing.
5. The script pins the published GitLab.com SSH host key, never force-pushes, never deletes branches or tags, refuses tag replacement, and checks current object IDs again after push. Non-fast-forward and protected branch conflicts remain for human review.
6. Git LFS objects, releases, issues, PRs/MRs and artifacts are separate migration work. No LFS or binary payload parity is claimed. No GitHub writes are performed.
7. Do not set this operations branch as the default. Select a game integration branch only after the current joint regression/device gates pass; no game branch is modified by this setup.

References:
- https://docs.gitlab.com/user/project/repository/mirror/pull/
- https://docs.gitlab.com/user/project/deploy_keys/
- https://docs.gitlab.com/user/gitlab_com/#ssh-known_hosts-entries
- https://docs.gitlab.com/ci/pipelines/schedules/
