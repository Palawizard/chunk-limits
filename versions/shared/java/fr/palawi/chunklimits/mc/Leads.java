package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.MobLeashAccessor;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.Mob;

/** Leads (RULE-02); one copy per version that changes how the game holds them. */
final class Leads {
    private Leads() {}

    /**
     * Whether the entity is on a lead; only mobs are in this version. A mob loaded from disk only finds
     * its lead holder at its first tick, after it is added; until then it has the saved holder alone.
     */
    static boolean leashed(Entity entity) {
        return entity instanceof Mob mob
                && (mob.isLeashed() || ((MobLeashAccessor) mob).chunklimits$leashInfoTag() != null);
    }
}
