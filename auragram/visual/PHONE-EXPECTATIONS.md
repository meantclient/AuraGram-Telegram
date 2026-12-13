# Native phone entry preview

The full no-login app must launch without an App Group and show the actual
authorization screen. The deterministic debug flag then opens phone entry without
submitting a number or code. Record passively with simctl and inspect timestamped frames.

The country selector and phone field must have equal-width, separate rounded
backgrounds: 52 pt tall, 11 pt between them inside the 115 pt input block. The
country title is centered vertically; the country-code and number fields retain
the native callbacks and mask. Rounded outlines must not overlap or end at
different right edges. The keyboard may be open, but must not cover the Continue
button. The title must say AuraGram, and the screen must remain visible.

This verifies layout and startup only, not a real account login, code delivery,
two-step verification or physical-device performance.
