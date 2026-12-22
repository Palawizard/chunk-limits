package fr.palawi.chunklimits.fabric;

import fr.palawi.chunklimits.core.Permission;
import fr.palawi.chunklimits.mc.Game;
import fr.palawi.chunklimits.mc.PermissionCheck;
import me.lucko.fabric.api.permissions.v0.Permissions;
import net.minecraft.server.level.ServerPlayer;

/**
 * The nodes of {@code PERM-01} through fabric-permissions-api, which the permission mods of Fabric
 * bring; a node they do not define falls back to its op level.
 */
final class FabricPermissions implements PermissionCheck {
    @Override
    public boolean has(ServerPlayer player, Permission permission) {
        return Permissions.check(player, permission.node(), Game.hasOpLevel(player, permission.opLevel()));
    }
}
