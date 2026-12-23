package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.count.ChunkKeys;
import fr.palawi.chunklimits.core.count.DimensionCounts;
import fr.palawi.chunklimits.core.count.PaletteCounts;
import fr.palawi.chunklimits.core.incident.Position;
import fr.palawi.chunklimits.core.rules.Exemption;
import fr.palawi.chunklimits.mixin.PersistentEntitySectionManagerAccessor;
import fr.palawi.chunklimits.mixin.ServerLevelAccessor;
import it.unimi.dsi.fastutil.longs.LongSet;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Consumer;
import java.util.function.Predicate;
import net.minecraft.core.BlockPos;
import net.minecraft.core.SectionPos;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.ExperienceOrb;
import net.minecraft.world.entity.item.ItemEntity;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.entity.projectile.Projectile;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.LevelChunk;
import net.minecraft.world.level.chunk.LevelChunkSection;
import net.minecraft.world.level.entity.EntitySectionStorage;

/** Reads the blocks and entities of a loaded chunk: palette counts, entity sections, positions. */
final class ChunkScan {
    private static final int[] NO_RULES = {};

    private ChunkScan() {}

    /**
     * One count per rule from the game's palette count of each section that can hold a target
     * (CNT-01); a section whose palette has no matching state is skipped.
     */
    static int[] blockCounts(DimensionCounts<BlockState, EntityType<?>> dimension, LevelChunk chunk) {
        PaletteCounts<BlockState> counts = dimension.paletteCounts();
        for (LevelChunkSection section : chunk.getSections()) {
            if (section.maybeHas(state -> dimension.blockRules(state).length > 0)) {
                section.getStates().count(counts::accept);
            }
        }
        return counts.counts();
    }

    /** The first block of the chunk that counts for the rule, lowest section first (CNT-04). */
    static Position firstBlock(DimensionCounts<BlockState, EntityType<?>> dimension, LevelChunk chunk, int rule) {
        Position[] found = new Position[1];
        scanBlocks(dimension, chunk, rule, position -> {
            found[0] = position;
            return false;
        });
        return found[0];
    }

    /** Every block of the chunk that counts for the rule (CNT-04). */
    static List<Position> blocks(DimensionCounts<BlockState, EntityType<?>> dimension, LevelChunk chunk, int rule) {
        List<Position> found = new ArrayList<>();
        scanBlocks(dimension, chunk, rule, found::add);
        return found;
    }

    /** Visits the blocks that count for the rule, lowest section first, while the visitor says so. */
    private static void scanBlocks(
            DimensionCounts<BlockState, EntityType<?>> dimension,
            LevelChunk chunk,
            int rule,
            Predicate<Position> visitor) {
        LevelChunkSection[] sections = chunk.getSections();
        for (int i = 0; i < sections.length; i++) {
            LevelChunkSection section = sections[i];
            if (!section.maybeHas(state -> contains(dimension.blockRules(state), rule))) {
                continue;
            }
            int baseY = SectionPos.sectionToBlockCoord(chunk.getSectionYFromSectionIndex(i));
            for (int y = 0; y < 16; y++) {
                for (int z = 0; z < 16; z++) {
                    for (int x = 0; x < 16; x++) {
                        if (contains(dimension.blockRules(section.getBlockState(x, y, z)), rule)
                                && !visitor.test(new Position(
                                        chunk.getPos().getMinBlockX() + x,
                                        baseY + y,
                                        chunk.getPos().getMinBlockZ() + z))) {
                            return;
                        }
                    }
                }
            }
        }
    }

    /** Every entity whose entity section lies in the chunk, as the entity counts place them. */
    private static void forEachEntity(ServerLevel level, long chunk, Consumer<Entity> action) {
        sectionStorage(level)
                .getExistingSectionsInChunk(chunk)
                .forEach(section -> section.getEntities().forEach(action));
    }

    /**
     * Counts the entities of a chunk per rule, exemptions left out, and marks each one.
     */
    static int[] countEntities(
            LimitServer state, DimensionCounts<BlockState, EntityType<?>> dimension, ServerLevel level, long chunk) {
        int[] counts = new int[state.counter().rules().size()];
        forEachEntity(level, chunk, entity -> {
            for (int rule : mark(state, dimension, entity, chunk)) {
                counts[rule]++;
            }
        });
        return counts;
    }

    /**
     * Marks the entity as counted in the chunk by {@code state}, so its moves and removals are followed;
     * an entity that no rule counts loses its mark.
     *
     * @return the rules that count it, not to be changed
     */
    static int[] mark(
            LimitServer state, DimensionCounts<BlockState, EntityType<?>> dimension, Entity entity, long chunk) {
        int[] rules = countingRules(dimension, entity);
        ((CountedEntity) entity)
                .chunklimits$count(rules.length == 0 ? null : new EntityCount(state, dimension, rules, chunk));
        return rules;
    }

    /** The rules that count the entity: those of its type, or none when it is exempt (RULE-02). */
    static int[] countingRules(DimensionCounts<BlockState, EntityType<?>> dimension, Entity entity) {
        int[] rules = dimension.entityRules(entity.getType());
        return rules.length == 0 || exemption(entity).exempt() ? NO_RULES : rules;
    }

    /** The first entity of the chunk that {@code state} counts for the rule, or null. */
    static Position firstEntity(LimitServer state, ServerLevel level, long chunk, int rule) {
        Position[] found = new Position[1];
        forEachEntity(level, chunk, entity -> {
            if (found[0] == null && counts(state, entity, chunk, rule)) {
                BlockPos pos = entity.blockPosition();
                found[0] = new Position(pos.getX(), pos.getY(), pos.getZ());
            }
        });
        return found[0];
    }

    /** Every entity of the chunk that {@code state} counts for the rule. */
    static List<Entity> entities(LimitServer state, ServerLevel level, long chunk, int rule) {
        List<Entity> found = new ArrayList<>();
        forEachEntity(level, chunk, entity -> {
            if (counts(state, entity, chunk, rule)) {
                found.add(entity);
            }
        });
        return found;
    }

    /** Whether {@code state} counts the entity for the rule in the chunk. */
    static boolean counts(LimitServer state, Entity entity, long chunk, int rule) {
        EntityCount count = ((CountedEntity) entity).chunklimits$count();
        return count != null && count.state() == state && count.chunk() == chunk && contains(count.rules(), rule);
    }

    /** The chunks that hold entities, loaded or waiting for their chunk; a copy. */
    static LongSet entityChunks(ServerLevel level) {
        return sectionStorage(level).getAllChunksWithExistingSections();
    }

    private static EntitySectionStorage<Entity> sectionStorage(ServerLevel level) {
        return ((PersistentEntitySectionManagerAccessor) ((ServerLevelAccessor) level).chunklimits$entityManager())
                .chunklimits$sectionStorage();
    }

    /** Why the entity is never counted (RULE-02), or {@link Exemption#NONE}. */
    static Exemption exemption(Entity entity) {
        return Exemption.of(
                entity instanceof Player
                        || entity instanceof ItemEntity
                        || entity instanceof ExperienceOrb
                        || entity instanceof Projectile,
                entity.hasCustomName(),
                Owners.owned(entity),
                Leads.leashed(entity),
                entity.hasPassenger(passenger -> passenger instanceof Player));
    }

    static long keyOf(LevelChunk chunk) {
        return chunkOf(chunk.getPos().getWorldPosition());
    }

    static long chunkOf(BlockPos pos) {
        return ChunkKeys.pack(SectionPos.blockToSectionCoord(pos.getX()), SectionPos.blockToSectionCoord(pos.getZ()));
    }

    static boolean contains(int[] rules, int rule) {
        for (int candidate : rules) {
            if (candidate == rule) {
                return true;
            }
        }
        return false;
    }
}
