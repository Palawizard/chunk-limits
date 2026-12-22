package fr.palawi.chunklimits.mc;

import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.Leashable;

/** Leads (RULE-02); one copy per version that changes how the game holds them. */
final class Leads {
    private Leads() {}

    /**
     * Whether the entity is on a lead. An entity loaded from disk only finds its lead holder at its
     * first tick, after it is added; until then its lead data holds the saved holder alone.
     */
    static boolean leashed(Entity entity) {
        return entity instanceof Leashable leashable && leashable.mayBeLeashed();
    }
}
