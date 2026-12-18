package fr.palawi.chunklimits.core.alert;

import static org.junit.jupiter.api.Assertions.assertEquals;

import fr.palawi.chunklimits.core.alert.AlertLine.Click;
import fr.palawi.chunklimits.core.alert.AlertLine.ClickAction;
import fr.palawi.chunklimits.core.alert.AlertMessages.RuleCount;
import fr.palawi.chunklimits.core.config.Json;
import fr.palawi.chunklimits.core.count.ChunkKeys;
import fr.palawi.chunklimits.core.incident.Incident;
import fr.palawi.chunklimits.core.incident.IncidentRegistry;
import fr.palawi.chunklimits.core.incident.Position;
import fr.palawi.chunklimits.core.rules.RuleSet;
import java.util.List;
import org.junit.jupiter.api.Test;

class ActionMessagesTest {
    private final IncidentRegistry registry = new IncidentRegistry(rules(), 200, 1200);

    private static RuleSet rules() {
        try {
            return RuleSet.read(Json.parse("""
                            [{"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 32}]
                            """), "rules");
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    /** Incident #1, 40 hoppers in chunk 7 -22. */
    private Incident hoppers() {
        Incident incident = registry.update("minecraft:overworld", ChunkKeys.pack(7, -22), 0, 40, 0);
        incident.position(new Position(120, 64, -340));
        return incident;
    }

    @Test
    void logsEachRemovalWithItsPositionAndReason() {
        assertEquals(
                "[Chunk Limits] #1 hoppers: broke minecraft:hopper at minecraft:overworld 120 70 -340,"
                        + " over the limit of 32",
                ActionMessages.removedLog(hoppers(), true, "minecraft:hopper", new Position(120, 70, -340)));
        assertEquals(
                "[Chunk Limits] #1 hoppers: removed minecraft:hopper_minecart at minecraft:overworld 1 2 3,"
                        + " over the limit of 32",
                ActionMessages.removedLog(registry.get(1), false, "minecraft:hopper_minecart", new Position(1, 2, 3)));
    }

    @Test
    void logsARemovalThatThrewOnceItsTargetWasGone() {
        assertEquals(
                "[Chunk Limits] #1 hoppers: broke minecraft:hopper at minecraft:overworld 1 2 3, over the limit"
                        + " of 32, but an error was thrown, so part of what it held may be lost",
                ActionMessages.errorLog(hoppers(), true, "minecraft:hopper", new Position(1, 2, 3), true));
    }

    @Test
    void logsARemovalThatLeftItsTarget() {
        Incident incident = hoppers();
        assertEquals(
                "[Chunk Limits] #1 hoppers: could not break minecraft:water at minecraft:overworld 1 2 3",
                ActionMessages.failedLog(incident, true, "minecraft:water", new Position(1, 2, 3)));
        assertEquals(
                "[Chunk Limits] #1 hoppers: could not remove minecraft:cow at minecraft:overworld 1 2 3",
                ActionMessages.failedLog(incident, false, "minecraft:cow", new Position(1, 2, 3)));
    }

    @Test
    void logsARemovalThatThrewAndLeftItsTarget() {
        Incident incident = hoppers();
        assertEquals(
                "[Chunk Limits] #1 hoppers: could not remove minecraft:donkey at minecraft:overworld 1 2 3:"
                        + " an error was thrown, and part of what it held may be on the ground",
                ActionMessages.errorLog(incident, false, "minecraft:donkey", new Position(1, 2, 3), false));
        assertEquals(
                "[Chunk Limits] #1 hoppers: could not break minecraft:hopper at minecraft:overworld 1 2 3",
                ActionMessages.errorLog(incident, true, "minecraft:hopper", new Position(1, 2, 3), false));
    }

    @Test
    void logsTheSkippedRemovals() {
        Incident incident = hoppers();
        assertEquals(
                "[Chunk Limits] #1 hoppers: removal skipped, action cap reached, 8 over the limit of 32 in"
                        + " minecraft:overworld chunk 7 -22",
                ActionMessages.cappedLog(incident, 8));
        assertEquals(
                "[Chunk Limits] #1 hoppers: removal skipped, 1 over the limit of 32 in minecraft:overworld chunk 7"
                        + " -22, the ender dragon and the wither are never removed",
                ActionMessages.neverRemovedLog(incident, 1));
    }

    @Test
    void namesTheActionForTheHover() {
        assertEquals("broke 1 block", ActionMessages.action(true, 1));
        assertEquals("broke 8 blocks", ActionMessages.action(true, 8));
        assertEquals("removed 1 entity", ActionMessages.action(false, 1));
        assertEquals("removed 10 entities", ActionMessages.action(false, 10));
    }

    @Test
    void buildsTheStaffLineOfAPass() {
        Incident incident = hoppers();
        incident.addAction(ActionMessages.action(true, 8));
        AlertLine line = ActionMessages.removed(incident, true, 8, 32, List.of());
        assertEquals(
                "[Chunk Limits] #1 hoppers 32/32: broke 8 blocks at minecraft:overworld 120 64 -340 [Teleport] [Show]",
                line.text());
        assertEquals(
                "Chunk 7 -22\nOver the limit: \nActions: broke 8 blocks",
                line.parts().get(1).hover());
        assertEquals(
                new Click(ClickAction.RUN_COMMAND, "/chunklimits tp 1"),
                line.parts().get(3).click());
        assertEquals(
                new Click(ClickAction.RUN_COMMAND, "/chunklimits show 1"),
                line.parts().get(5).click());
    }

    @Test
    void namesTheChunkWhenTheIncidentHasNoPosition() {
        Incident incident = registry.update("minecraft:the_nether", ChunkKeys.pack(-1, 2), 0, 40, 0);
        assertEquals(
                "[Chunk Limits] #1 hoppers 33/32: removed 7 entities at minecraft:the_nether chunk -1 2 [Teleport]"
                        + " [Show]",
                ActionMessages.removed(incident, false, 7, 33, List.of(new RuleCount("hoppers", 33, 32)))
                        .text());
    }
}
