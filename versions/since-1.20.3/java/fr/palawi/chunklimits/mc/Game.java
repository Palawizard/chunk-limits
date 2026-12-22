package fr.palawi.chunklimits.mc;

import net.minecraft.commands.CommandSourceStack;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.level.GameRules;
import net.minecraft.world.level.levelgen.Heightmap;

/** Calls whose signature changes between Minecraft versions; one copy per version that changes one. */
public final class Game {
    private Game() {}

    static boolean allowed(CommandSourceStack source, int opLevel) {
        return source.hasPermission(opLevel);
    }

    public static boolean hasOpLevel(ServerPlayer player, int opLevel) {
        return player.hasPermissions(opLevel);
    }

    /** Moves a player to another place, in any level; false when another mod cancelled a change of level. */
    static boolean teleport(
            ServerPlayer player, ServerLevel level, double x, double y, double z, float yaw, float pitch) {
        player.teleportTo(level, x, y, z, yaw, pitch);
        // The game does not say that a change of dimension was cancelled.
        return player.level() == level;
    }

    /** The y above the highest motion-blocking block of a column, its chunk loaded first. */
    static int surface(ServerLevel level, int x, int z) {
        level.getChunk(x >> 4, z >> 4);
        return level.getHeight(Heightmap.Types.MOTION_BLOCKING, x, z);
    }

    /** False while {@code /tick freeze} holds the game. */
    static boolean runsNormally(MinecraftServer server) {
        return server.tickRateManager().runsNormally();
    }

    /** Whether removed entities drop items: the {@code doEntityDrops} rule. */
    static boolean entityDrops(ServerLevel level) {
        return level.getGameRules().getBoolean(GameRules.RULE_DOENTITYDROPS);
    }
}
