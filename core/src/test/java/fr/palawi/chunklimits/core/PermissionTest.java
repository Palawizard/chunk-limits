package fr.palawi.chunklimits.core;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.Test;

class PermissionTest {
    @Test
    void theNodesAreTheOnesOfTheSpec() {
        assertEquals(
                List.of(
                        "chunklimits.alerts",
                        "chunklimits.bypass",
                        "chunklimits.command.status",
                        "chunklimits.command.list",
                        "chunklimits.command.here",
                        "chunklimits.command.tp",
                        "chunklimits.command.show",
                        "chunklimits.command.alerts",
                        "chunklimits.command.reload",
                        "chunklimits.command.top"),
                Arrays.stream(Permission.values()).map(Permission::node).toList());
    }

    @Test
    void onlyReloadNeedsOpLevelThree() {
        for (Permission permission : Permission.values()) {
            assertEquals(permission == Permission.COMMAND_RELOAD ? 3 : 2, permission.opLevel(), permission.node());
        }
    }
}
