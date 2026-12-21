# Tenderwhile

A **visit** lasts from entering to leaving. **Outside** is a neutral screen after Leave. Your seat is the camera origin. The **second chair** represents someone or something the visitor misses. Sitting needs no description or timer. The **stone** is an optional tactile object. **Light** is the room's visual appearance, never a measure of emotional state.

## Code arrangement

- The Room module owns visit rules. Its interface accepts actions and resolves a light for a supplied local hour. The implementation knows nothing about SwiftUI, clocks, imagery, devices or storage. Tests use that same interface. SwiftPM compiles these sources for tests. Xcode compiles them directly into the iPhone app.
- The app module owns presentation. VisitView translates controls into actions and reads the clock at the time seam. SwiftUI's timeline and calendar are the live adapter. RoomArt.swift assembles the room and its pendant control. RoomLayout maps the artwork to screen coordinates. RoomRenderer.swift submits lighting changes to the bundled Metal shader in Relight.txt. The GPU pass is demand-driven. Stone.swift owns the SceneKit mesh, lighting and haptics. StonePose maps normalized input to constrained pose and brightness without depending on a renderer. Only the view knows a finger is down. Visit keeps the stone held between touches. Taps and VoiceOver toggle the same state. A roll leaves it held. No hold is persisted or linked to the chair.
- Changes to visit behavior start in Tests. Changes to physical interaction or lighting composition start in App/Stone.swift or App/RoomArt.swift and require simulator screenshots. The image atlas has four equal tiles ordered Morning, Amber, Dusk, Midnight.
- Chair.swift defines optional personalization and the ChairStore seam. Companion receives a ChairFile adapter and supplies the saved artwork to the renderer. ChairEditor owns an unsaved draft. ChairArt draws a transparent layer in outlook coordinates, which Metal projects and lights alongside the window.

The approach is a short, interruptible visit state. Approach.swift computes the four steps, half turn and seated camera pose from elapsed seconds. Footsteps.swift owns the audio player and the sound ends with this state. SittingClock.swift advances only during active seated ambience. The renderer projects the room, computes dappled shadows and draws small particles in the light. Pause freezes their positions. A debug-only switch simulates the visit's reduced-motion policy for UI checks.

SeatMotion.swift owns Core Motion and polls on render frames. Gaze.swift filters relative angles and locates the pendant. Relight.txt uses the same angles to project the side walls and lake and animates the outdoor view on the seated clock.

ChairWords.swift presents the personalized menu, draft and archive. Companion supplies time and IDs and updates observable state only after storage succeeds. Chair details and entries share one atomic record. Writing changes leave the rendered texture untouched.

StoneGrain limits tactile taps by travel and elapsed time. StoneFeedback samples a small grayscale map using the resting projection and the mesh UV mapping, so the correspondence is approximate during rotation. The moving light is a SceneKit surface modifier. Visit distinguishes returning to the room from resting in place. The landing task stops on interruption, and the synthetic sound plays only on an enabled set-down.
