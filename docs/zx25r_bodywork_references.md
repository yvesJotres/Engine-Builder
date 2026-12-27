# 2020 Kawasaki Ninja ZX-25R bodywork references

Target presets are the Indonesian 2020 ZX-25R and ZX-25R SE. The measurement photo shows the KRT SE. Apply its side profile only where the standard model shares the panel shape. The launch standard came in Metallic Spark Black. The SE used a smoked windscreen and a passenger-seat cover, so those parts require variant-specific checks.

## Downloads references

| File and time | Evidence | Applicability |
| --- | --- | --- |
| `Zx25r stock exhaust #zx25r #zx25rsound.mp4`, 00:00.550 and 00:11.555 | Analog tachometer with adjacent LCD, screen, tank-to-seat seam, side trim and right footrest | Green first-generation-style bike. The clip does not establish the exact model year. |
| `Suara Kawasaki ZX25r Knalpot Original Standard ｜ Sound Check & Geber Maksimal.mp4`, embedded cover | KRT graphics, full right rear three-quarter view, upswept tail, compact low right exhaust and stepped side cowling | Matches the launch KRT studio livery. The local MP4 contains audio and a still cover. |
| `Kawasaki ZX25R stock exhaust #kawasaki #ninja #zx25r #kawasakininja.mp4`, 00:04.807 and 00:10.634 | Different instrument display and black/green trim, oblique right-side pass | Do not carry the cockpit or trim into the 2020 preset. |
| `Kawasaki Ninja ZX-25R (2023) - Modified Stock Exhaust Sound and Flyby.mp4`, 00:09.110 and 00:24.953 | Front three-quarter and elevated right-side silencer outlet | Later bike with a modified exhaust. Excluded from 2020 component measurements. |
| `🔴suara knalpot standar zx25r.mp4` and `Pure Sound Stock Exhaust Kawasaki Ninja ZX25R - HD Sound!.mp4`, embedded covers | Blue bike right-side detail and first-generation cockpit illustration, respectively | No time-varying imagery in the local files. No dimensions taken from either cover. |

Selected full-resolution stills are in [the reference folder](reference_images/bodywork/kawasaki_zx25r/).

## Measurements and game comparison

SOURCED launch dimensions are 1,380 mm wheelbase, 785 mm seat height and 1,980 × 750 × 1,110 mm overall. [Launch specification](https://www.gridoto.com/read/222237073/full-review-kawasaki-ninja-zx-25r-tenaga-tembus-50-dk-ini-spesifikasi-lengkapnya), [variant differences](https://oto.detik.com/motor/d-5088550/selisih-harga-rp-169-juta-ini-beda-ninja-zx-25r-standard-dan-abs-se).

The 2,560 × 1,625 KRT studio image has axle centers at approximately (593, 1070) and (1980, 1080), and a ground line at y = 1364 px. Wheelbase sets the scale at 0.995 mm/px. The projection uses x relative to the front axle and ground-relative y. The visual fit retains a roughly 13 mm discrepancy at the tyre contact line due to registration and tyre profiles. The image-derived seat and screen heights are each about 10 mm below the launch figures. Treat the photo coordinates as approximate projected landmarks. [Studio image and source](https://paultan.org/2020/07/15/2020-kawasaki-zx-25r-now-in-thailand-rm36450/kawasaki-zx-25r-2020-indonesia-bm-8-2/).

| Landmark | Photo px | ESTIMATE fore/aft from front axle | ESTIMATE height above ground | Existing game |
| --- | --- | ---: | ---: | --- |
| Rider seat dip | (1000, 585) | −975 mm | 775 mm | Plan height 767 mm. The tank crown limits the seat plan below its 785 mm target. |
| Tank crown | (1315, 383) | −662 mm | 976 mm | Shell bounds top at 797 mm, about 179 mm below the profile. |
| Painted tail tip | (448, 382) | −1,524 mm | 977 mm | About −1,410 mm and 867 mm from the seat plan and sport tail profile. |
| Windscreen peak | (1796, 258) | −183 mm | 1,100 mm | Missing windscreen and upper cowl. |
| Headlight nose tip | (2127, 601) | +146 mm | 759 mm | Missing headlight housing and nose. |
| Belly fairing lower front corner | (1668, 1223) | −310 mm | 140 mm | Missing lower cowling. |

The right-side overlays register orthographic game screenshots to the axle span and mean axle height. Blue shows lit game surfaces. The KRT image is shared as a side-profile reference in the standard preset overlay. The rendered baselines cover front, top, right and rear three-quarter views. Only the right side is photo-registered. Neither the overlay nor the launch overall width determines local panel widths, curvature, or depth.

- [SE overlay](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r_se-side-overlay.jpg) and [SE game views](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r_se-game-views.jpg)
- [Standard overlay](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r-side-overlay.jpg) and [standard game views](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r-game-views.jpg)

## Implemented exterior

`scripts/model/bike/parts/bodywork_zx25r.gd` builds both 2020 variants around the existing front axle. It uses the same measured side profile for the shared panels, with a clear screen and passenger pad on the standard and a smoked screen and painted passenger cover on the SE. A separate tank crown profile follows the raised hump in the side image while keeping the existing lower-shell clearance and pump position. The seat and front mudguard use the chassis' existing bodywork replacement path and the existing Parts-view group. The cockpit uses the analog/LCD layout visible at 00:00.550. The modelled lenses and instrument faces are static.

| Dimension | Before | After | Evidence |
| --- | ---: | ---: | --- |
| Wheelbase | 1,380 mm | 1,380 mm | SOURCED launch specification |
| Rider seat dip | 767 mm | 785 mm | SOURCED launch specification |
| Tank crown above ground | 797 mm | 982 mm | ESTIMATE from the 976 mm side landmark, with interpolation between the crown sections |
| Tail tip behind front axle | 1,410 mm | 1,524 mm | ESTIMATE scaled from studio side view |
| Windscreen high point | Missing | 1,108 mm | SOURCED 1,110 mm overall, ESTIMATE screen location in the side view |
| Main cowling outer width | Missing | Up to 518 mm | ESTIMATE from video proportions and chassis fit |
| Tank widest section | 290 mm | 384 mm | ESTIMATE from cockpit proportions and current-shell clearance |
| Mirrors, tip to tip | Missing | 708 mm | ESTIMATE from oblique views |
| Front tyre under mudguard | Generic mudguard | Approx. 15–25 mm static radial gap | ESTIMATE modelled to the stock tyre envelope |

The user approved estimates for width, curvature and mount fit. The outside surfaces are rendering geometry. Hidden bracket construction and panel thickness still need measured references. The tail joins and fairing contours are simplified, and the in-game stock exhaust and mechanical assembly have their own accuracy gaps.

## Verification

- [SE views](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r_se-bodywork.jpg) and [SE overlay](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r_se-bodywork-overlay.jpg)
- [Standard views](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r-bodywork.jpg) and [standard overlay](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r-bodywork-overlay.jpg)
- [SE assembly with bodywork fitted and hidden](reference_images/bodywork/kawasaki_zx25r/kawasaki_zx25r_se-fit-inspection.jpg)

The side overlay brings the windscreen, nose, tank crown and tail tip close to the reference. The plate hanger is simplified and the in-game clip-ons sit lower in the overlay. Front, top, both sides and both three-quarter views were reviewed for each preset. Only the right-side image supplies a calibrated comparison.

`zx25r_geometry_test.gd` and `authored_bodywork_test.gd` passed on Windows Godot 4.7.2. The ZX-25R test samples the front mudguard triangles against the stock wheel's swept radial envelope. A static `ClipCheck` diagnostic sampled 344,296 points for the standard and 352,790 for the SE. It reported four bodywork contacts per preset at the two nose brackets on the head tube (7.90 mm) and the two mudguard stays on the axle castings (1.48 mm). These pairs are the modeled attachment points. The scan checks mesh vertices against supported solid proxies and cannot certify clearance between all surfaces or through suspension and steering travel.

No Android device appeared in `adb devices`. This was verified in the local desktop build. The shared checkout contained unrelated changes and was not used to publish an OTA patch.

## Open geometry

The period photos and the later related OEM parts catalogue identify the upper, side and lower cowls and tail covers. Panel section widths, bracket mounting coordinates, tank cross-sections and shell thickness remain unknown. The video views are oblique, with no verified scale in the depth direction. A scaled front and overhead view with compatible side imagery, a scan, dimensioned drawings or physical measurements would resolve the exterior. Fit around the radiator, fork and controls also needs confirmation through their travel. [Related Kawasaki parts catalogue](https://kawasakikorea.com/post_file_download.cm?c=YTo1OntzOjEwOiJib2FyZF9jb2RlIjtzOjIyOiJiMjAyMjEwMjg1NzI0Y2U0YTBmOWYxIjtzOjk6InBvc3RfY29kZSI7czoyMjoicDIwMjIxMDI4NGYwYWY2ZmFmZTg0MiI7czo5OiJmaWxlX2NvZGUiO3M6MjI6InAyMDIyMTAyODQ1ZDg4ZGRiYjUzNGIiO3M6MTk6InBvc3RfZG93bmxvYWRfdG9rZW4iO3M6MTM6IjZhMTI0NzUwMGJkMGIiO3M6MTE6Im1lbWJlcl9jb2RlIjtOO30%3D#page=11).
