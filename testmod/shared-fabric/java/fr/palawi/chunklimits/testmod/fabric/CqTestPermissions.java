package fr.palawi.chunklimits.testmod.fabric;

import me.lucko.fabric.api.permissions.v0.PermissionCheckEvent;
import net.fabricmc.fabric.api.util.TriState;

/** Stands for a permission mod: gives one node to everyone, refuses another to everyone, defines no other. */
final class CqTestPermissions {
    private static final String GIVEN = "chunklimits.command.status";
    private static final String REFUSED = "chunklimits.command.top";

    private CqTestPermissions() {}

    static void register() {
        PermissionCheckEvent.EVENT.register((source, permission) -> switch (permission) {
            case GIVEN -> TriState.TRUE;
            case REFUSED -> TriState.FALSE;
            default -> TriState.DEFAULT;
        });
    }
}
