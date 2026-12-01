# Valdora: native sandbox water presentation / receiver geometry

Stand 01.12.2026. Additive continuation of draft #247, product baseline `b53fa64dcb41988801522e28cc1f27479bf44a83`. This is not a full gameplay, device, Vulkan or APK acceptance.

## Implemented
- Real source transfer using authorized GitHub/GitLab connectors. GitLab transport commit `0741b55975b64b4ebc8729d60072a8456803e2f3` holds a 19-file public source slice, each Git blob verified in the Linux sandbox. It is not a full checkout or a second canonical product commit.
- Native official Godot 4.7.2.stable.official.ed1daf0bf; original well GLB SHA-256 `eec26a01480d535920d6bc39e98c02d8ec3f2a521316f07b14c2407181f0b81b`. Exact original jug and three cups verified by GitHub blob IDs `0db300cfae944104f2de43b85e447190c273955c`, `20d5bd14f2c7ebeea904d215aabe4c398dbbaf4e`, `e06d096472398716ef58c457a06d309c2023523e`, `37c0e93cb6ae23bc8cdf34dc6533737f9c51268c`.
- Rounded droplet alpha mask, one shared 32x32 texture rather than solid rectangular billboards. No new generation/asset credits.
- Receiver-specific presentation ripple radius based on actual original mouth geometry: jug 40 mm maximum, cups 72 mm configured maximum. Preserve generic splash default 220 mm and existing CPU particle count. This is a bounded visual effect, not a physical fluid simulation.
- Existing mission ownership, saves, character movement, well model, collision contract, timing and contact thresholds unchanged.
- New native test registered as `i01_water_fx_native` in tools/check_prototype.py. Architecture declaration sections for the three affected files updated from their actual source; whole-repository generator verification remains outstanding.

## Executed on the native engine
The exact product scripts and real imported GLB resources ran in an isolated presentation fixture, using the previously documented material/collider adapter instead of the full unrelated village/character dependency graph. No character or quest/save controller was instantiated. Positive rerun:
- Original well asset contract 54/54, measured ring clearance 37.367 mm.
- Rope and splash regression 265/265.
- Operation Prima water 29/29.
- New I-01 prop/clock/stream/vessel/alpha-mask test 343/343.
- Total 691 checks, zero failures, no script/parse errors in the four final test logs.
- With old pre-pause code, 4 expected failures in the earlier 233-check regression. With the prior b53fa64d splash/vessel presentation, the expanded test yields 76 failures (opaque billboard and oversize ripples); after fix, 0 failures. This establishes that the tests detect the observed defects.
- Smallest measured mouth radii: jug 45.9644 mm, Julia/Silvanus cups 82.9832 mm, player cup 78.2000 mm. Maximum observed final ripple radius 40.0 mm at jug and 45.8182 mm during each sampled cup pour. Maximum stream endpoint residual 0.0000001192093 m. Flow samples: well 48, each cup 18. These are isolated presentation measurements, not wrist/sole-contact results.
- Six actual 1280x720 Godot Compatibility frames rendered through Xvfb/Mesa llvmpipe. Software graphics, not Fold7, Vulkan or full scene. The visual probe deliberately includes no character. No graphical acceptance flag changed.
- Fresh native installation using exact existing bootstrap and pinned original archives for engine, JDK and Android SDK verified 11,946 files (including system tool entries); export templates still absent because Drive connector rejects the 1,281,349,702-byte archive above its 256 MiB transfer limit.

Tested final source blobs:
- well_splash.gd `127998f09eaa136eda1fb1fee0370084123d0ee2`
- i01_water_motion.gd `7cd469cdb7c645a0386431888386718f5d81f82c`
- i01_props.gd `9f92700a5682e1e528213ae1374db06859b13baf`
- i01_water_fx_native_test.gd `5d3fa6f9e456debf53299e0bfcac8ab6fa807b66`

## Remaining gates
Full source/asset closure and complete native I-01 including original youth rig, hand/foot contacts and original mission loop remain unverified. Previous GitLab #3138544430 failed at the original-youth output pin check, not at a tested new water effect. Do not relax pins. Full architecture regeneration/check, actual device/rendering, authentic Rokoko/articy native exports and a new signed game APK remain open. No main merge or store release. No external paid generation.
