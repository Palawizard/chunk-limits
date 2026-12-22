package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.Permission;
import fr.palawi.chunklimits.core.alert.AlertGate;
import fr.palawi.chunklimits.core.alert.AlertLine;
import fr.palawi.chunklimits.core.alert.AlertMessages;
import fr.palawi.chunklimits.core.incident.Incident;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import net.minecraft.network.chat.Component;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerPlayer;

/**
 * The alert lines sent to staff chat (ALR-01, ALR-03): the online players who hold
 * {@code chunklimits.alerts} and have not turned alerts off. {@link AlertGate} decides which lines
 * go out. Server thread only.
 */
public final class StaffAlerts {
    private static final int TICKS_PER_SECOND = 20;

    private final MinecraftServer server;
    private final AlertGate gate;
    private final Set<UUID> alertsOff;

    /**
     * @param previous the alerts before a config reload, whose players with alerts off stay so and
     *     whose cooldowns and folded lines go on
     */
    StaffAlerts(MinecraftServer server, int cooldownSeconds, int maxLinesPerMinute, StaffAlerts previous) {
        this.server = server;
        gate = previous == null
                ? new AlertGate(cooldownSeconds * TICKS_PER_SECOND, maxLinesPerMinute)
                : previous.gate.reloaded(cooldownSeconds * TICKS_PER_SECOND, maxLinesPerMinute);
        alertsOff = previous == null ? new HashSet<>() : previous.alertsOff;
    }

    /** A new incident, with every rule over its limit in its chunk. */
    void opened(Incident incident, List<AlertMessages.RuleCount> overInChunk, long tick) {
        if (gate.offer(incident.dimension(), incident.chunk(), incident.ruleName(), tick, false)
                == AlertGate.Decision.SEND) {
            send(AlertMessages.incident(incident, overInChunk));
        }
    }

    /** A line that reports an action on the incident, held back by neither the cooldown nor the cap (REM-04). */
    void acted(Incident incident, AlertLine line, long tick) {
        if (gate.offer(incident.dimension(), incident.chunk(), incident.ruleName(), tick, true)
                == AlertGate.Decision.SEND) {
            send(line);
        }
    }

    void tick(long tick) {
        int folded = gate.takeFolded(tick);
        if (folded > 0) {
            send(AlertMessages.folded(folded));
        }
    }

    /** {@code /chunklimits alerts on|off}, kept until the server stops. */
    public void alerts(UUID player, boolean on) {
        if (on) {
            alertsOff.remove(player);
        } else {
            alertsOff.add(player);
        }
    }

    private void send(AlertLine line) {
        Component component = ChatComponents.of(line);
        PermissionCheck permissions = ChunkLimitsMod.permissions();
        for (ServerPlayer player : server.getPlayerList().getPlayers()) {
            if (!alertsOff.contains(player.getUUID()) && permissions.has(player, Permission.ALERTS)) {
                player.sendSystemMessage(component);
            }
        }
    }
}
