package fr.palawi.chunklimits.testmod;

import net.minecraft.core.BlockPos;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.TickTask;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.monster.Pillager;
import net.minecraft.world.entity.raid.Raid;

/** A raid; one copy per version that changes how one starts. */
final class CqRaid {
    private CqRaid() {}

    /** Runs a task later, out of the command that asks for it. */
    static void later(MinecraftServer server, Runnable task) {
        server.schedule(new TickTask(server.getTickCount(), task));
    }

    /** Has the pillager join a new raid as the waves do. */
    static void join(ServerLevel level, BlockPos pos, Pillager pillager) {
        new Raid(pos, level.getDifficulty()).joinRaid(level, 1, pillager, pos, false);
    }
}
