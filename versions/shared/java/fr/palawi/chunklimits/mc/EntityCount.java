package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.count.DimensionCounts;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.level.block.state.BlockState;

/**
 * The rules an entity counts for and the chunk it counts in, so that its removal or move takes
 * back exactly what its add gave, whatever happened to it since (named, tamed, leashed). The chunk
 * changes in place, so a move allocates nothing.
 */
public final class EntityCount {
    private final LimitServer state;
    private final DimensionCounts<BlockState, EntityType<?>> dimension;
    private final int[] rules;
    private long chunk;

    /** @param state the server state that counted it; a reloaded config starts a new one */
    EntityCount(LimitServer state, DimensionCounts<BlockState, EntityType<?>> dimension, int[] rules, long chunk) {
        this.state = state;
        this.dimension = dimension;
        this.rules = rules;
        this.chunk = chunk;
    }

    LimitServer state() {
        return state;
    }

    DimensionCounts<BlockState, EntityType<?>> dimension() {
        return dimension;
    }

    int[] rules() {
        return rules;
    }

    long chunk() {
        return chunk;
    }

    void chunk(long chunk) {
        this.chunk = chunk;
    }
}
