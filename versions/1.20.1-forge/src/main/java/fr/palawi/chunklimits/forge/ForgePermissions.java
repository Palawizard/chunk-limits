package fr.palawi.chunklimits.forge;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.core.Permission;
import fr.palawi.chunklimits.mc.Game;
import fr.palawi.chunklimits.mc.PermissionCheck;
import java.util.EnumMap;
import java.util.Map;
import net.minecraft.server.level.ServerPlayer;
import net.minecraftforge.server.permission.PermissionAPI;
import net.minecraftforge.server.permission.events.PermissionGatherEvent;
import net.minecraftforge.server.permission.nodes.PermissionNode;
import net.minecraftforge.server.permission.nodes.PermissionTypes;

/**
 * The nodes of {@code PERM-01} through Forge's {@code PermissionAPI}, so a permission mod
 * decides; a node it does not define falls back to the node's op level.
 */
final class ForgePermissions implements PermissionCheck {
    private final Map<Permission, PermissionNode<Boolean>> nodes = new EnumMap<>(Permission.class);

    ForgePermissions() {
        for (Permission permission : Permission.values()) {
            nodes.put(
                    permission,
                    new PermissionNode<>(
                            ModInfo.MOD_ID,
                            permission.path(),
                            PermissionTypes.BOOLEAN,
                            (player, uuid, context) ->
                                    player != null && Game.hasOpLevel(player, permission.opLevel())));
        }
    }

    void gather(PermissionGatherEvent.Nodes event) {
        nodes.values().forEach(event::addNodes);
    }

    @Override
    public boolean has(ServerPlayer player, Permission permission) {
        return PermissionAPI.getPermission(player, nodes.get(permission));
    }
}
