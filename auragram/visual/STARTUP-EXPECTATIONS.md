# Full-app startup expectations

Written before evaluating the full-app recording for the personal-signing fix.

The test starts a new, empty simulator installation, forcing the App Group URL
to be unavailable. No account is created, phone number entered, or login attempted.

The passive recording may initially show SpringBoard and the launch transition.
A short empty launch surface is allowed while local startup completes. By the
authorization-ready checkpoint plus the three-second settling period, the real
authorization/welcome screen must be visible and readable. A persistent black
surface, an error code screen, or a spinner without the authorization screen is
a failure even when the process remains alive. The recording must show actual
app content, not only a ready file or successful simctl exit.

The native introductory animation is unchanged by this fix. The storage and
keychain changes must not add flickering overlays or repeatedly replace the root
screen. Review the recording's timestamped frames and final screenshot; record
the observed frame/time range in the resulting report. Simulator success still
requires checking the personally signed IPA on the user's actual iPhone.
