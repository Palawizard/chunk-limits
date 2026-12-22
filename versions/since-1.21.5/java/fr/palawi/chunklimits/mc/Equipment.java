package fr.palawi.chunklimits.mc;

import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.Mob;

/** Equipment a mob drops for sure; one copy per version that changes its drop chances. */
final class Equipment {
    private Equipment() {}

    /** Whether the drop is guaranteed: the item was picked up or given. */
    static boolean preserved(Mob mob, EquipmentSlot slot) {
        return mob.getDropChances().isPreserved(slot);
    }
}
