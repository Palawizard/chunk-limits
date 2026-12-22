package fr.palawi.chunklimits.mc;

import java.util.Set;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.server.permissions.Permission;
import net.minecraft.server.permissions.PermissionLevel;
import net.minecraft.world.level.gamerules.GameRules;
import net.minecraft.world.level.levelgen.Heightmap;

/** Calls whose signature changes between Minecraft versions; one copy per version that changes one. */
public final class Game {
    private Game() {}

    static boolean allowed(CommandSourceStack source, int opLevel) {
        return source.permissions().hasPermission(commands(opLevel));
    }

    public static boolean hasOpLevel(ServerPlayer player, int opLevel) {
        return player.permissions().hasPermission(commands(opLevel));
    }

    /** The game's own permission for the commands of an op level. */
    private static Permission commands(int opLevel) {
        return new Permission.HasCommandLevel(PermissionLevel.byId(opLevel));
    }

    /** Moves a player to another place, in any level; false when another mod cancelled it. */
    static boolean teleport(
            ServerPlayer player, ServerLevel level, double x, double y, double z, float yaw, float pitch) {
        return player.teleportTo(level, x, y, z, Set.of(), yaw, pitch, true);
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
        return level.getGameRules().get(GameRules.ENTITY_DROPS);
    }
}
