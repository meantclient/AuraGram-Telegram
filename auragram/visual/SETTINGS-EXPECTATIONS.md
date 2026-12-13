# Settings and cosmetics preview expectations

Before recording: the preview must display the actual production settings views,
including the passport and NFT components, without a Telegram account or API keys.
It uses a fictional preview identity; it does not demonstrate server-side grants.

The recorded sequence is hub top, hub bottom after scrolling, appearance, badges,
privacy, the local gift catalogue, its collection market, and all four onboarding pages. Settings fixture changes
are intentionally immediate. Onboarding transitions must fade and move the content
over about 0.36 seconds while the upper-left decoration rotates. The outgoing page
fades for 0.12 seconds, then the new page enters for 0.24 seconds on a soft spring.
Old and new titles must never be visible together or look doubled.
Button icons keep their size, titles fit, and buttons stay inside the safe area.
The final backward transition disables animations and must change immediately.
The gift catalogue follows the supplied references: three Premium duration cards,
All/My/Collectible tabs and a three-column gift grid with price pills and Market ribbons.
The collection has a three-column patterned grid and working price/model/background/pattern filters.
Only Aura is spent. The wallet fixture must reject duplicate purchases, reused promo codes,
unauthorized grants, purchases of one's own listing and insufficient funds without changing the balance.
Resale must atomically move ownership and payment, remove the listing, clear a stale equipped gift,
and reject a second purchase. Gifting moves ownership without currency; Premium gifts extend expiry.
Text and controls
must fit the phone width; scrollable pages must preserve their natural content
height. The passport must show its avatar, nickname, badge and NFT status without
clipping or overlapping the next card. The collectible grid must remain inside
the screen and allow vertical scrolling. The bottom page content must remain
reachable. Confirm that the final recording contains app screens and not just
SpringBoard, and assess the timestamped frames alongside the thirteen screenshots,
including the filtered collection and the gift details modal.

The fixture does not test authenticated account behavior, entitlement enforcement,
or actual privacy/network operations. Those require separate device checks.
