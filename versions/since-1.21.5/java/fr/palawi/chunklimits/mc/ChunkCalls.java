package fr.palawi.chunklimits.mc;

import net.minecraft.core.BlockPos;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.LevelChunk;

/** What {@code Level.setBlock} calls after a change; one copy per version that changes it. */
final class ChunkCalls {
    private ChunkCalls() {}

    /** Has the chunk written at the next save. */
    static void unsaved(LevelChunk chunk) {
        chunk.markUnsaved();
    }

    /** Tells the points of interest, such as a villager's job site, about the change. */
    static void pointsOfInterest(ServerLevel level, BlockPos pos, BlockState old, BlockState now) {
        level.updatePOIOnBlockStateChange(pos, old, now);
    }
}
