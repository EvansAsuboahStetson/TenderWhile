# Before release

- Test on physical iPhones including VoiceOver, largest text sizes, Reduce Motion, haptics, interruptions and app switcher concealment. Verify runtime traffic and storage isolation on device.
- Review copy, Help behavior and artwork with intended users. Help is static and has no live assistance.
- Status changes and Still here are deferred. Check long writing sessions and large archives on device. Verify file protection, backup exclusion, keyboard privacy, photo handling and removal on a locked physical device before distribution.
- Follow the [TestFlight checklist](TESTFLIGHT.md) for distribution signing, iCloud deployment and release review. Distribution requires owner approval.
- Verify seated orientation direction, drift, recentering and power use on physical iPhones. Simulator angles exercise rendering only.
- Review stone texture strength, silent mode, landing audio timing and sustained GPU load on physical iPhones.

Verify tray motion, haptic timing, VoiceOver and reduced motion on hardware. Exercise microphone refusal, short and two-minute recordings, interruption, lock, playback routing, protected file cleanup and large archive performance with synthetic material before release.
Check sustained weather rendering, sensor tracking, silent mode and stereo mix on a physical iPhone.

TW-41. The owner confirmed the existing room visit and return on iPhone before the change. Exercise the new share extension on hardware with synthetic Photos, screenshots and selected text, including cancellation, lock, interruption, relaunch, accessibility, the outdoor seat and different place names. Check representative image sizes, protection, removal, uninstall and fresh-install handoff reset. Confirm the device-only Keychain handoff and no outbound traffic on hardware.

TW-42. Verify microphone consent and refusal on hardware. Simulator permission revocation did not produce a refusal during automated launch. The interrupted capture was cleared on launch. Test saving a synthetic spoken take, interruption and the two-minute limit, playback after a relaunch and unplugging headphones. Review the seal and outdoor view with motion and accessibility settings.
