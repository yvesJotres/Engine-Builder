# 2020 Kawasaki ZX-25R stock exhaust

Scope is the visual stock underbelly system for the 2020 Indonesian ZX-25R and ZX-25R ABS SE. The model has a two-piece outer chamber with five pressed grooves and a continuous peripheral seam, a curved heat shield, and a rolled outlet collar with recessed concentric rings. It uses the existing header and inlet hardpoints, thermal sections and gas/acoustic layout. Visible plume, flame and SPL meter placement track the new outlet lip. A non-stock system or custom muffler asset keeps its existing render path.

## Reference evidence

- The embedded cover of `Suara Kawasaki ZX25r Knalpot Original Standard ｜ Sound Check & Geber Maksimal.mp4` in Downloads shows the KRT exhaust mounted under the right swingarm. The embedded cover of `🔴suara knalpot standar zx25r.mp4` shows the shield curvature, two visible fasteners and concentric outlet on the blue bike. [KRT cover](reference_images/bodywork/kawasaki_zx25r/stock-2020-krt-right-rear-cover.png), [blue cover](reference_images/exhaust/kawasaki_zx25r/download-stock-blue-cover.png)
- The 2020 KRT studio profile establishes the outlet height, forward offset from the axle and chamber profile. It is scaled over the published 1,380 mm wheelbase. [Launch specifications](https://www.gridoto.com/read/222237073/full-review-kawasaki-ninja-zx-25r-tenaga-tembus-50-dk-ini-spesifikasi-lengkapnya), [studio photo](https://paultan.org/2020/07/15/2020-kawasaki-zx-25r-now-in-thailand-rm36450/kawasaki-zx-25r-2020-indonesia-bm-8-2/)
- Loose stamped K698 OEM assembly from a related 2020–22 Japanese ZX250E corroborates the flattened two-piece pressing, perimeter seam, catalyst neck and nested outlet. The unidentified wall thickness and exact bends are not taken from the oblique listing photos. [OEM assembly listing](https://store.shopping.yahoo.co.jp/ichihamabuhinshop/130512110.html), [outlet](reference_images/exhaust/kawasaki_zx25r/k698-outlet.jpg), [case and headers](reference_images/exhaust/kawasaki_zx25r/k698-case-and-headers.jpg)
- Kawasaki identifies a 4–2–1 layout and a bypass pipe on the ZX-25R. The graphic model retains the existing four primaries, collector, converter and their mounting arrangement. [Kawasaki Heavy Industries technical account](https://answers.khi.co.jp/en/mobility/20210731e-03/)

## Dimensions

| Item | Visual model | Classification |
| --- | --- | --- |
| Wheelbase | 1,380 mm | SOURCED launch specification |
| Outlet centre | 265 mm ahead of the rear axle, 305 mm above ground | Photo-derived from (about 860, 1057) in the KRT profile, scaled at 0.995 mm/px |
| Chamber length | 233 mm in side projection | Photo-derived from the side profile, ends partly obscured by the shield |
| Chamber bottom | 136 mm above game ground | Photo-derived target about 139 mm at the visible low edge |
| Chamber width | 262 mm at widest station | ESTIMATE using shape of the detached OEM chamber and model packaging |
| Shield lateral curvature | Up to 15 mm bow across the section | ESTIMATE from the oblique mounted covers |
| Outlet direction | Rearward, outboard to rider's right, and upward | ESTIMATE from the mounted and loose references. Fit uses the previous layout's lateral outlet centre and bore. |
| Underside pressings | Five grooves spaced approximately 35 mm apart, approximately 15 mm wide and 4.2 mm deep | Five visible in the detached OEM case photo. Spacing, width and depth are ESTIMATES. |

The photos describe the external shell. The user asked for the closest fit possible with those references. Exact chamber width, shield depth, outlet angle, internal walls and front-to-rear mounting dimensions would require measurements. The rear shield is modeled separately so the current reference fit can be inspected. The 2023 modified-stock flyby is a different configuration and was excluded.

## Desktop checks

[Standard and SE renders](reference_images/exhaust/kawasaki_zx25r/stock-exhaust-game.jpg) · [OEM detail comparison](reference_images/exhaust/kawasaki_zx25r/stock-exhaust-detail.jpg) · [Side fit overlay](reference_images/exhaust/kawasaki_zx25r/stock-exhaust-overlay.jpg) · [Inspection with bodywork hidden](reference_images/exhaust/kawasaki_zx25r/stock-exhaust-inspection.jpg)

Each preset was viewed from front, sides, top, and rear three-quarter in the desktop game. The side overlay is the calibrated comparison. The integration test exercises stock Standard and SE, sport exhaust fallback, Ninja 300 isolation, outlet-effect alignment, and gas-layout preservation. It passed on Godot 4.7.2. Android testing requires a reachable device.

The static mesh-to-solid scan reported zero contacts for the dedicated parts for both presets across 413,272 and 451,491 samples respectively. The integration test also checks the rear tyre envelope at 4 mm steps through 116 mm of compression about the existing in-game pivot, using the displayed axle position as the starting point. This is a geometry sweep, with the actual sag and linkage still unverified. Exhaust options and shared mounting regression tests passed. [2020 launch report with rear wheel travel](https://aftermarketplus.id/aktual/motor/spesifikasi-lengkap-kawasaki-ninja-zx-25r-4-silinder)

Godot logged a scene-cull light-indexing error while closing the earlier bodywork-hidden captures. The images saved, and the same error reproduced using the shared sport exhaust path. The final isolated close-ups rendered without that error. The model is verified on the desktop and remains unpublished.
