package fr.palawi.chunklimits.core.marker;

import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;
import java.util.function.BiConsumer;

/**
 * The marker set each player sees (CMD-04) and the tick it ends at. The caller takes the sets
 * handed back off the player's client.
 *
 * @param <P> the player key
 * @param <M> what was sent to the player
 */
public final class MarkerSets<P, M> {
    private record Entry<M>(M markers, long endTick) {}

    private final Map<P, Entry<M>> sets = new HashMap<>();

    /** Keeps {@code markers} for the player until {@code endTick}, in place of their previous set. */
    public void put(P player, M markers, long endTick) {
        sets.put(player, new Entry<>(markers, endTick));
    }

    /** Drops the player's set; what it held, or null when there was no set. */
    public M remove(P player) {
        Entry<M> previous = sets.remove(player);
        return previous == null ? null : previous.markers();
    }

    /** Drops every set that ends at or before {@code tick}, handing each player and what it held. */
    public void expire(long tick, BiConsumer<P, M> removed) {
        Iterator<Map.Entry<P, Entry<M>>> entries = sets.entrySet().iterator();
        while (entries.hasNext()) {
            Map.Entry<P, Entry<M>> entry = entries.next();
            if (entry.getValue().endTick() <= tick) {
                entries.remove();
                removed.accept(entry.getKey(), entry.getValue().markers());
            }
        }
    }

    public void forEach(BiConsumer<P, M> action) {
        sets.forEach((player, entry) -> action.accept(player, entry.markers()));
    }

    public boolean isEmpty() {
        return sets.isEmpty();
    }
}
