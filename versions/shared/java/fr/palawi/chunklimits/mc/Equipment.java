package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.MobEquipmentInvoker;
import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.Mob;

/** Equipment a mob drops for sure; one copy per version that changes its drop chances. */
final class Equipment {
    private Equipment() {}

    /** Whether the drop is guaranteed, with a chance over 1: the item was picked up or given. */
    static boolean preserved(Mob mob, EquipmentSlot slot) {
        return ((MobEquipmentInvoker) mob).chunklimits$equipmentDropChance(slot) > 1.0f;
    }
}
