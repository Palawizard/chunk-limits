package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.core.alert.PlayerNotices;
import fr.palawi.chunklimits.core.alert.RefusalLog;
import fr.palawi.chunklimits.core.config.Config;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * What the actions of the config (DENY, REM) keep between two events: the folded refusal log
 * lines, the spacing of player messages and the removal passes. Made with each config; a reload hands
 * them to the next one. Server thread only.
 */
final class LimitActions {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);
    private static final int TICKS_PER_SECOND = 20;
    private static final int NOTICE_GAP_TICKS = 2 * TICKS_PER_SECOND;

    private final RefusalLog refusalLog;
    private final PlayerNotices notices;
    private final Removals removals;

    LimitActions(Config config, LimitActions previous) {
        int cooldownTicks = config.alertsCooldownSeconds() * TICKS_PER_SECOND;
        if (previous == null) {
            refusalLog = new RefusalLog(cooldownTicks);
            notices = new PlayerNotices(NOTICE_GAP_TICKS);
            removals = new Removals(config, null);
        } else {
            refusalLog = previous.refusalLog.reloaded(cooldownTicks);
            notices = previous.notices;
            removals = new Removals(config, previous.removals);
        }
    }

    void refused(String dimension, long chunk, String rule, long tick) {
        refusalLog.refused(dimension, chunk, rule, tick, LimitActions::log);
    }

    /** Whether a message to this player goes out now (MSG-01). */
    boolean notice(UUID player, long tick) {
        return notices.send(player, tick);
    }

    Removals removals() {
        return removals;
    }

    void tick(LimitServer state) {
        refusalLog.tick(state.now(), LimitActions::log);
        removals.tick(state);
    }

    private static void log(RefusalLog.Line line) {
        LOGGER.info("[{}] {}", ModInfo.MOD_ID, line.text());
    }
}
