package fr.palawi.chunklimits.core.alert;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import fr.palawi.chunklimits.core.count.ChunkKeys;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

/**
 * Random alerts, actions and reloads: every action goes out, no other line passes a full window or
 * the cooldown of its chunk and rule, and every folded line is reported within a minute.
 */
class AlertGateSequenceTest {
    private static final int MINUTE_TICKS = 1200;

    @ParameterizedTest
    @ValueSource(longs = {1, 2, 3, 7, 42})
    void holdsTheCapAndTheCooldownsAndReportsEveryFoldedLine(long seed) {
        Random random = new Random(seed);
        int cap = 1 + random.nextInt(8);
        int cooldown = random.nextInt(400);
        AlertGate gate = new AlertGate(cooldown, cap);
        Map<String, Long> cooling = new HashMap<>();
        List<Long> sent = new ArrayList<>();
        int waiting = 0;
        long oldestWaiting = 0;
        for (long tick = 0; tick < 20_000; tick++) {
            if (random.nextInt(2000) == 0) {
                cap = 1 + random.nextInt(8);
                cooldown = random.nextInt(400);
                gate = gate.reloaded(cooldown, cap);
            }
            if (random.nextInt(40) == 0) {
                boolean action = random.nextInt(3) == 0;
                boolean room = inWindow(sent, tick) < cap;
                long chunk = ChunkKeys.pack(random.nextInt(6), 0);
                String rule = "rule" + random.nextInt(2);
                String key = chunk + rule;
                boolean held = !action && cooling.containsKey(key) && tick - cooling.get(key) < cooldown;
                AlertGate.Decision decision = gate.offer("minecraft:overworld", chunk, rule, tick, action);
                assertEquals(held, decision == AlertGate.Decision.COOLDOWN, "cooldown at tick " + tick);
                if (action) {
                    assertEquals(AlertGate.Decision.SEND, decision, "action at tick " + tick);
                }
                if (decision == AlertGate.Decision.SEND) {
                    assertTrue(action || room, "line over the cap at tick " + tick);
                    sent.add(tick);
                    cooling.put(key, tick);
                } else if (decision == AlertGate.Decision.FOLDED) {
                    oldestWaiting = waiting == 0 ? tick : oldestWaiting;
                    waiting++;
                }
            }
            int reported = gate.takeFolded(tick);
            int inForce = cooldown;
            long now = tick;
            cooling.values().removeIf(last -> now - last >= inForce);
            if (reported > 0) {
                assertEquals(waiting, reported, "folded lines at tick " + tick);
                waiting = 0;
                sent.add(tick);
            }
            assertTrue(waiting == 0 || tick - oldestWaiting < MINUTE_TICKS, "a line still waits at tick " + tick);
        }
    }

    private static long inWindow(List<Long> sent, long tick) {
        return sent.stream().filter(at -> tick - at < MINUTE_TICKS).count();
    }
}
