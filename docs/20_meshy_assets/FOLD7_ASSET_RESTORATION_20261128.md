# Asset restoration: Fold7 test branch

Base: 9f66de1d584b0d7351131f050487705de8334d1c. The previous run
46160061200 produced a 781414686-byte APK, but recovered zero of the
19 canonical missing-source/review families. The exact original temple
was not supplied. This is not a size-optimization acceptance.

The restoration workflow keeps the existing playable snapshot unchanged.
It requires every pinned recovery family, saves hash-verified originals
only in the private runner directory, generates independent 30k/2K
close-range and 9k/1K mobile review variants, and feeds the same original
temple into the existing metric architecture/LOD pipeline. High/Ultra
selects the close-range review variant. The exported APK must contain all
non-ignored GLB derivatives and the exact recovery catalogue; the asset
inventory records actual exported payload hashes. No minimum APK size
is used as a quality proxy.

Private input: repository Actions secret IMPERATHEN_MESHY_API_KEY
(or MESHY_API_KEY), or the optional IMPERATHEN_MESHY_SOURCE_LINKS JSON
mapping exact task IDs to signed GLB URLs. A local operator can instead
use --local-models with verified task-ID GLBs from the private backup.
No key, signed URL or original is committed. A missing input is a failed
restoration, not a successful build with empty models.

Important: review models are deliberately not marked as animated units.
Rigging, skin weights, equipment attachment, canonical story/army/shop
assignment and Fold7 visual acceptance remain separate work. The
existing production motion and voice gates are not weakened. No new
Meshy generation or paid regeneration is submitted.
