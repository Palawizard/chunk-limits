package fr.palawi.chunklimits.testmod.fabric;

import me.lucko.fabric.api.permissions.v0.PermissionCheckEvent;
import net.fabricmc.fabric.api.util.TriState;

/** Stands for a permission mod: gives one node to everyone and leaves the others undefined. */
final class CqTestPermissions {
    private static final String GIVEN = "chunklimits.command.status";

    private CqTestPermissions() {}

    static void register() {
        PermissionCheckEvent.EVENT.register(
                (source, permission) -> GIVEN.equals(permission) ? TriState.TRUE : TriState.DEFAULT);
    }
}
