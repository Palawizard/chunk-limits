package fr.palawi.chunklimits.core.alert;

import java.util.ArrayDeque;
import java.util.HashMap;
import java.util.Map;

/**
 * Which alert lines reach staff chat (ALR-03); the console and the log get every line anyway.
 * After a line for a (dimension, chunk, rule), the next ones wait out {@code cooldownTicks},
 * unless they report an action. On top, at most {@code maxLinesPerMinute} lines go out in any
 * 1200 ticks; the lines past it are counted and reported in one line as soon as the window has
 * room again. A line that reports an action always goes out, as staff must know what the mod
 * changed in the world; it still takes a slot of the window. Actions alone can so keep the window
 * full: the folded line then goes out 1200 ticks after the first line it counts. Server thread only.
 */
public final class AlertGate {
    private static final int MINUTE_TICKS = 1200;

    public enum Decision {
        SEND,
        /** Held back by the cooldown of its chunk and rule: dropped. */
        COOLDOWN,
        /** Held back by the server-wide cap: counted for the folded line. */
        FOLDED
    }

    private record Key(String dimension, long chunk, int rule) {}

    private final int cooldownTicks;
    private final int maxLinesPerMinute;
    private final Map<Key, Long> lastLine = new HashMap<>();
    private final ArrayDeque<Long> sentTicks = new ArrayDeque<>();
    private int folded;
    /** The tick of the first line counted in {@code folded}. */
    private long foldedSince;

    public AlertGate(int cooldownTicks, int maxLinesPerMinute) {
        if (cooldownTicks < 0 || maxLinesPerMinute < 1) {
            throw new IllegalArgumentException("cooldown must not be negative and the cap at least 1");
        }
        this.cooldownTicks = cooldownTicks;
        this.maxLinesPerMinute = maxLinesPerMinute;
    }

    /**
     * The gate for a reloaded config: the folded lines and the lines of the last minute go on, so
     * the server-wide cap holds over a reload; the cooldowns per chunk and rule start over, since
     * the rule indexes change.
     */
    public AlertGate reloaded(int newCooldownTicks, int newMaxLinesPerMinute) {
        AlertGate next = new AlertGate(newCooldownTicks, newMaxLinesPerMinute);
        next.sentTicks.addAll(sentTicks);
        next.folded = folded;
        next.foldedSince = foldedSince;
        return next;
    }

    /**
     * Decides for one alert line about a chunk and rule.
     *
     * @param action whether the line reports an action, which neither the cooldown nor the cap holds back
     */
    public Decision offer(String dimension, long chunk, int rule, long tick, boolean action) {
        Key key = new Key(dimension, chunk, rule);
        Long last = lastLine.get(key);
        if (!action && last != null && tick - last < cooldownTicks) {
            return Decision.COOLDOWN;
        }
        if (!hasRoom(tick) && !action) {
            if (folded == 0) {
                foldedSince = tick;
            }
            folded++;
            return Decision.FOLDED;
        }
        sentTicks.addLast(tick);
        lastLine.put(key, tick);
        return Decision.SEND;
    }

    /**
     * Called each tick: the number of lines folded since the last report, once the window has
     * room for the folded line or the first of them waited 1200 ticks (the folded line then takes
     * a slot); 0 otherwise. Also forgets the cooldowns that ran out.
     */
    public int takeFolded(long tick) {
        lastLine.values().removeIf(last -> tick - last >= cooldownTicks);
        if (folded == 0 || (!hasRoom(tick) && tick - foldedSince < MINUTE_TICKS)) {
            return 0;
        }
        sentTicks.addLast(tick);
        int count = folded;
        folded = 0;
        return count;
    }

    private boolean hasRoom(long tick) {
        while (!sentTicks.isEmpty() && tick - sentTicks.peekFirst() >= MINUTE_TICKS) {
            sentTicks.removeFirst();
        }
        return sentTicks.size() < maxLinesPerMinute;
    }
}
