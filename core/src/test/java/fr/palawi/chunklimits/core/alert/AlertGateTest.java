package fr.palawi.chunklimits.core.alert;

import static fr.palawi.chunklimits.core.alert.AlertGate.Decision.COOLDOWN;
import static fr.palawi.chunklimits.core.alert.AlertGate.Decision.FOLDED;
import static fr.palawi.chunklimits.core.alert.AlertGate.Decision.SEND;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import fr.palawi.chunklimits.core.count.ChunkKeys;
import org.junit.jupiter.api.Test;

class AlertGateTest {
    private static final String OVERWORLD = "minecraft:overworld";
    private static final long CHUNK = ChunkKeys.pack(7, -22);
    private static final int COOLDOWN_TICKS = 6000;

    private final AlertGate gate = new AlertGate(COOLDOWN_TICKS, 10);

    @Test
    void holdsBackTheSameChunkAndRuleDuringTheCooldown() {
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, 0, false));
        assertEquals(COOLDOWN, gate.offer(OVERWORLD, CHUNK, 0, COOLDOWN_TICKS - 1, false));
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 1, 1, false));
        assertEquals(SEND, gate.offer(OVERWORLD, ChunkKeys.pack(8, -22), 0, 1, false));
        assertEquals(SEND, gate.offer("minecraft:the_nether", CHUNK, 0, 1, false));
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, COOLDOWN_TICKS, false));
    }

    @Test
    void alwaysSendsAnAction() {
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, 0, false));
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, 10, true));
        assertEquals(COOLDOWN, gate.offer(OVERWORLD, CHUNK, 0, 20, false));
    }

    @Test
    void foldsTheLinesPastTheCapIntoOne() {
        for (int i = 0; i < 10; i++) {
            assertEquals(SEND, gate.offer(OVERWORLD, ChunkKeys.pack(i, 0), 0, i, false));
        }
        for (int i = 10; i < 14; i++) {
            assertEquals(FOLDED, gate.offer(OVERWORLD, ChunkKeys.pack(i, 0), 0, 100, false));
        }
        assertEquals(0, gate.takeFolded(1199));
        // The first line leaves the window at tick 1200: room for the folded line.
        assertEquals(4, gate.takeFolded(1200));
        assertEquals(0, gate.takeFolded(1201));
        assertEquals(SEND, gate.offer(OVERWORLD, ChunkKeys.pack(20, 0), 0, 1201, false));
        assertEquals(FOLDED, gate.offer(OVERWORLD, ChunkKeys.pack(21, 0), 0, 1201, false));
    }

    @Test
    void sendsActionsPastTheCap() {
        for (int i = 0; i < 10; i++) {
            gate.offer(OVERWORLD, ChunkKeys.pack(i, 0), 0, 0, false);
        }
        assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, 5, true));
        assertEquals(FOLDED, gate.offer(OVERWORLD, ChunkKeys.pack(30, 0), 0, 6, false));
        assertEquals(1, gate.takeFolded(1200));
        for (int i = 0; i < 8; i++) {
            assertEquals(SEND, gate.offer(OVERWORLD, ChunkKeys.pack(40 + i, 0), 0, 1200, false));
        }
        assertEquals(
                FOLDED,
                gate.offer(OVERWORLD, ChunkKeys.pack(50, 0), 0, 1200, false),
                "the action and the folded line still hold a slot each");
    }

    @Test
    void reportsTheFoldedLinesEachMinuteWhileActionsFillTheWindow() {
        // Ten actions every 600 ticks: the window never has room.
        for (int tick = 0; tick < 100; tick += 10) {
            assertEquals(SEND, gate.offer(OVERWORLD, CHUNK, 0, tick, true));
        }
        assertEquals(FOLDED, gate.offer(OVERWORLD, ChunkKeys.pack(1, 0), 0, 100, false));
        AlertGate next = gate.reloaded(COOLDOWN_TICKS, 10);
        assertEquals(FOLDED, next.offer(OVERWORLD, ChunkKeys.pack(2, 0), 0, 200, false));
        for (int tick = 201; tick < 2600; tick++) {
            if (tick % 600 < 100 && tick % 10 == 0) {
                assertEquals(SEND, next.offer(OVERWORLD, CHUNK, 0, tick, true));
            }
            if (tick == 1500) {
                assertEquals(FOLDED, next.offer(OVERWORLD, ChunkKeys.pack(3, 0), 0, tick, false));
            }
            int expected = tick == 1300 ? 2 : 0;
            assertEquals(expected, next.takeFolded(tick), "tick " + tick);
        }
    }

    @Test
    void doesNotCountHeldBackLinesAgainstTheCap() {
        AlertGate small = new AlertGate(COOLDOWN_TICKS, 2);
        assertEquals(SEND, small.offer(OVERWORLD, CHUNK, 0, 0, false));
        for (int i = 0; i < 5; i++) {
            assertEquals(COOLDOWN, small.offer(OVERWORLD, CHUNK, 0, 1, false));
        }
        assertEquals(SEND, small.offer(OVERWORLD, CHUNK, 1, 2, false));
        assertEquals(0, small.takeFolded(3));
    }

    @Test
    void aReloadKeepsTheFoldedLinesAndTheWindowButNotTheCooldowns() {
        for (int i = 0; i < 10; i++) {
            gate.offer(OVERWORLD, ChunkKeys.pack(i, 0), 0, 0, false);
        }
        assertEquals(FOLDED, gate.offer(OVERWORLD, CHUNK, 0, 5, false));
        AlertGate next = gate.reloaded(COOLDOWN_TICKS, 10);
        assertEquals(FOLDED, next.offer(OVERWORLD, ChunkKeys.pack(30, 0), 0, 6, false));
        assertEquals(2, next.takeFolded(1200));
        assertEquals(SEND, next.offer(OVERWORLD, ChunkKeys.pack(0, 0), 0, 1201, false));
    }

    @Test
    void refusesWrongSettings() {
        assertThrows(IllegalArgumentException.class, () -> new AlertGate(-1, 10));
        assertThrows(IllegalArgumentException.class, () -> new AlertGate(0, 0));
    }
}
