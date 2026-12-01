package io.carwars.nearby

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class FaceCropMathTest {

    @Test
    fun `first detected face snaps immediately and clamps inside image`() {
        val tracker = FaceCropTracker(smoothing = 0.25f)
        val sq = tracker.update(FaceRect(0.0f, 0.0f, 0.2f, 0.2f), 320, 240)
        assertEquals(0, sq.left)
        assertEquals(0, sq.top)
        assertTrue(sq.size in 60..240)
    }

    @Test
    fun `subsequent face motion is smoothed exponentially`() {
        val tracker = FaceCropTracker(smoothing = 0.25f)
        val first = tracker.update(FaceRect(0.2f, 0.3f, 0.4f, 0.6f), 320, 240)
        val second = tracker.update(FaceRect(0.6f, 0.3f, 0.8f, 0.6f), 320, 240)
        assertTrue(second.left > first.left, "crop should move toward new face")
        assertTrue(second.left < 160, "smoothing should prevent instant jump")
    }

    @Test
    fun `missing face holds last crop then eases back to center`() {
        val tracker = FaceCropTracker(smoothing = 0.5f, holdFrames = 3)
        val locked = tracker.update(FaceRect(0.05f, 0.1f, 0.25f, 0.4f), 320, 240)
        val held = tracker.update(null, 320, 240)
        assertEquals(locked, held, "brief loss should hold previous crop")

        var current = held
        repeat(10) { current = tracker.update(null, 320, 240) }
        assertTrue(current.left > locked.left, "extended loss should ease toward center")
    }

    @Test
    fun `pickPrimaryFace selects largest area`() {
        assertNull(FaceCropTracker.pickPrimaryFace(emptyList()))
        val small = FaceRect(0.1f, 0.1f, 0.2f, 0.2f)
        val big = FaceRect(0.4f, 0.2f, 0.7f, 0.6f)
        assertEquals(big, FaceCropTracker.pickPrimaryFace(listOf(small, big)))
    }

    @Test
    fun `upright rotation handles front camera landscape orientations`() {
        assertEquals(270, FaceCropTracker.computeUprightRotationDeg(270, 0, true))
        assertEquals(0, FaceCropTracker.computeUprightRotationDeg(270, 1, true))
        assertEquals(180, FaceCropTracker.computeUprightRotationDeg(270, 3, true))
    }
}
