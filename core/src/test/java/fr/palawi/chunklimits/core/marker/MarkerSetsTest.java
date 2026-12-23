package fr.palawi.chunklimits.core.marker;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;

class MarkerSetsTest {
    private final MarkerSets<String, String> sets = new MarkerSets<>();

    private Map<String, String> expire(long tick) {
        Map<String, String> removed = new HashMap<>();
        sets.expire(tick, removed::put);
        return removed;
    }

    @Test
    void removeHandsBackTheLastSet() {
        sets.put("staff", "cows", 100);
        sets.put("staff", "hoppers", 200);
        assertEquals("hoppers", sets.remove("staff"));
        assertTrue(sets.isEmpty());
    }

    @Test
    void showOffWithoutASetRemovesNothing() {
        assertNull(sets.remove("staff"));
    }

    @Test
    void aSetEndsAtItsTickAndNotBefore() {
        sets.put("staff", "cows", 100);
        sets.put("other", "hoppers", 150);
        assertEquals(Map.of(), expire(99));
        assertEquals(Map.of("staff", "cows"), expire(100));
        assertFalse(sets.isEmpty());
        assertEquals(Map.of("other", "hoppers"), expire(400));
        assertTrue(sets.isEmpty());
    }

    @Test
    void aReplacedSetTakesTheNewEnd() {
        sets.put("staff", "cows", 100);
        sets.put("staff", "hoppers", 300);
        assertEquals(Map.of(), expire(200));
        assertEquals(Map.of("staff", "hoppers"), expire(300));
    }

    @Test
    void visitsTheSetsStillKept() {
        sets.put("staff", "cows", 100);
        sets.put("other", "hoppers", 200);
        expire(100);
        Map<String, String> seen = new HashMap<>();
        sets.forEach(seen::put);
        assertEquals(Map.of("other", "hoppers"), seen);
    }
}
