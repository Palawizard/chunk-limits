package fr.palawi.chunklimits.testmod;

import net.minecraft.commands.CommandSourceStack;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.server.permissions.Permissions;
import net.minecraft.server.players.NameAndId;
import net.minecraft.server.players.PlayerList;

/** Operators; one copy per version that changes how the game names a player or an op level. */
final class CqOps {
    private CqOps() {}

    static boolean staff(CommandSourceStack source) {
        return source.permissions().hasPermission(Permissions.COMMANDS_GAMEMASTER);
    }

    static void op(PlayerList players, ServerPlayer player) {
        players.op(new NameAndId(player.getGameProfile()));
    }

    static void deop(PlayerList players, ServerPlayer player) {
        players.deop(new NameAndId(player.getGameProfile()));
    }
}
